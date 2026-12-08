// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
// Generic, polite page reader for directory sites that have no API.
// 1. Read robots.txt and obey it (Disallow rules and Crawl-delay).
// 2. Find project pages through the site's own sitemap.
// 3. Read only each page's public summary: title, description, and outbound links.
// It never logs in, never submits forms, and stops at a page limit.

import { getText, loadRobots, robotsAllows } from '../http.js';
import { cleanText, decodeEntities, isWebsite, parseUrl } from '../util.js';

function tag(html, re) {
  const m = re.exec(html);
  return m ? decodeEntities(m[1]).trim() : null;
}

function metaContent(html, key) {
  const k = key.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  return (
    tag(html, new RegExp(`<meta[^>]+(?:property|name)=["']${k}["'][^>]*content=["']([^"']*)["']`, 'i')) ||
    tag(html, new RegExp(`<meta[^>]+content=["']([^"']*)["'][^>]*(?:property|name)=["']${k}["']`, 'i'))
  );
}

/** Pull a page's public summary out of its HTML. */
export function extractPage(html, pageUrl, { siteName } = {}) {
  const pageHost = parseUrl(pageUrl)?.hostname.replace(/^www\./, '');
  let title = metaContent(html, 'og:title') || tag(html, /<title[^>]*>([^<]*)<\/title>/i) || tag(html, /<h1[^>]*>([\s\S]*?)<\/h1>/i);
  if (title) {
    title = cleanText(title, 120)
      .replace(/^(about|explore)\s+/i, '')
      .replace(siteName ? new RegExp(`\\s*[|\\-–—:]\\s*${siteName}.*$`, 'i') : /$^/, '')
      .trim();
  }
  const description = cleanText(metaContent(html, 'og:description') || metaContent(html, 'description'), 400);

  const links = [];
  for (const m of html.matchAll(/<a\b[^>]*href=["']([^"'#]+)["'][^>]*>/gi)) {
    const u = parseUrl(decodeEntities(m[1]));
    if (!u || !/^https?:$/.test(u.protocol)) continue;
    const host = u.hostname.replace(/^www\./, '');
    if (host === pageHost || host.endsWith('.' + pageHost)) continue;
    links.push(u.href);
  }
  const find = (re) => links.find((l) => re.test(l)) || null;
  return {
    title,
    description,
    website: links.find(isWebsite) || null,
    github: find(/github\.com\/[^/]+/i),
    twitter: find(/(twitter|x)\.com\/[^/]+/i),
  };
}

/** Collect page URLs from a sitemap or sitemap index (nested up to 3 levels). */
export async function sitemapUrls(sitemapUrl, robots, depth = 0, delayMs = 2000) {
  if (depth > 3) return [];
  const xml = await getText(sitemapUrl, { delayMs, accept: 'application/xml,text/xml' });
  const locs = [...xml.matchAll(/<loc>\s*([^<\s]+)\s*<\/loc>/gi)].map((m) => decodeEntities(m[1]));
  if (/<sitemapindex/i.test(xml)) {
    const nested = [];
    for (const loc of locs) {
      try {
        nested.push(...(await sitemapUrls(loc, robots, depth + 1, delayMs)));
      } catch {
        /* skip a broken child sitemap */
      }
    }
    return nested;
  }
  return locs;
}

/**
 * Read a directory site.
 * @param {object} cfg
 * @param {string} cfg.origin       e.g. https://www.cardanocube.com
 * @param {RegExp} cfg.pagePattern  which sitemap URLs are project pages
 * @param {string} cfg.source       source id written on each record
 * @param {string} [cfg.siteName]   trimmed from page titles
 * @param {number} [cfg.maxPages]   hard stop
 */
/** No sitemap? Walk the site's own listing pages (and their "next page" links) to find project pages. */
export async function crawlListings({ seeds, pagePattern, listPattern, robots, delayMs, maxListPages = 60, log }) {
  const queue = [...seeds];
  const seenLists = new Set();
  const found = new Set();
  while (queue.length && seenLists.size < maxListPages) {
    const url = queue.shift();
    if (seenLists.has(url)) continue;
    seenLists.add(url);
    const u = parseUrl(url);
    if (!u || !robotsAllows(robots, u.pathname + u.search)) continue;
    let html;
    try {
      html = await getText(url, { delayMs, accept: 'text/html', retries: 1 });
    } catch (err) {
      log(`  listing ${url} skipped (${err.message})`);
      continue;
    }
    for (const m of html.matchAll(/<a\b[^>]*href=["']([^"'#]+)["']/gi)) {
      let link;
      try {
        link = new URL(decodeEntities(m[1]), url);
      } catch {
        continue;
      }
      if (link.host !== u.host) continue;
      if (pagePattern.test(link.pathname)) found.add(link.origin + link.pathname);
      else if (listPattern && listPattern.test(link.pathname + link.search)) queue.push(link.href);
    }
  }
  return [...found];
}

export async function readDirectory({ origin, pagePattern, source, siteName, seeds = [], listPattern = null, maxPages = 1500, minDelayMs = 2000, log = console.log }) {
  const robots = await loadRobots(origin);
  if (robots.unreachable) throw new Error(`${source}: robots.txt unreachable, not crawling`);
  const delayMs = Math.max(minDelayMs, (robots.crawlDelay || 0) * 1000);
  const maps = robots.sitemaps.length ? robots.sitemaps : [origin + '/sitemap.xml'];

  const seen = new Set();
  for (const sm of maps) {
    try {
      for (const u of await sitemapUrls(sm, robots, 0, delayMs)) seen.add(u.split('#')[0]);
    } catch (err) {
      log(`  ${source}: sitemap ${sm} failed (${err.message})`);
    }
  }
  const pages = [...seen].filter((u) => {
    const p = parseUrl(u);
    return p && pagePattern.test(p.pathname) && robotsAllows(robots, p.pathname + p.search);
  });
  if (!pages.length && seeds.length) {
    log(`  ${source}: no project pages in a sitemap, reading the site's listing pages instead`);
    pages.push(...(await crawlListings({ seeds, pagePattern, listPattern, robots, delayMs, log })));
  }
  log(`  ${source}: ${pages.length} project pages allowed by robots.txt (reading up to ${maxPages}, ${delayMs / 1000}s apart)`);

  const records = [];
  for (const pageUrl of pages.slice(0, maxPages)) {
    try {
      const html = await getText(pageUrl, { delayMs, accept: 'text/html', retries: 2 });
      const info = extractPage(html, pageUrl, { siteName });
      if (!info.title) continue;
      records.push({
        source,
        name: info.title,
        website: info.website,
        description: info.description,
        category: null,
        url: pageUrl,
        github: info.github,
        twitter: info.twitter,
      });
    } catch (err) {
      log(`  ${source}: skipped ${pageUrl} (${err.message})`);
    }
  }
  return records;
}
