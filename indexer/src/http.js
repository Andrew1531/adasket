// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
// Polite HTTP client: one queue per host, a delay between requests, retries with
// back-off, a clear User-Agent, and robots.txt rules for every HTML page we read.

import { sleep } from './util.js';

export const USER_AGENT =
  'ADASKET-Indexer/0.1 (+https://adasket.net; https://github.com/Andrew1531/adasket)';

const lastHit = new Map(); // host -> timestamp of the last request
const robotsCache = new Map(); // origin -> parsed rules

export class HttpError extends Error {
  constructor(status, url) {
    super(`HTTP ${status} for ${url}`);
    this.status = status;
    this.url = url;
  }
}

async function waitTurn(host, delayMs) {
  const prev = lastHit.get(host) || 0;
  const wait = prev + delayMs - Date.now();
  if (wait > 0) await sleep(wait);
  lastHit.set(host, Date.now());
}

/**
 * GET a URL. `delayMs` is the minimum gap between two requests to the same host.
 * Retries on network errors, 429 and 5xx, honouring Retry-After when given.
 */
export async function get(url, { delayMs = 1000, retries = 3, accept, timeoutMs = 30000, headers = {} } = {}) {
  const host = new URL(url).host;
  let attempt = 0;
  for (;;) {
    await waitTurn(host, delayMs);
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), timeoutMs);
    try {
      const res = await fetch(url, {
        headers: { 'User-Agent': USER_AGENT, Accept: accept || '*/*', ...headers },
        signal: ctrl.signal,
        redirect: 'follow',
      });
      if (res.ok) return res;
      if ((res.status === 429 || res.status >= 500) && attempt < retries) {
        const ra = Number(res.headers.get('retry-after'));
        await sleep(Number.isFinite(ra) && ra > 0 ? ra * 1000 : 2000 * 2 ** attempt);
        attempt++;
        continue;
      }
      throw new HttpError(res.status, url);
    } catch (err) {
      if (err instanceof HttpError) throw err;
      if (attempt >= retries) throw err;
      await sleep(2000 * 2 ** attempt);
      attempt++;
    } finally {
      clearTimeout(timer);
    }
  }
}

export async function getJson(url, opts = {}) {
  const res = await get(url, { accept: 'application/json', ...opts });
  return res.json();
}

export async function getText(url, opts = {}) {
  const res = await get(url, opts);
  return res.text();
}

/** Parse robots.txt into the rules that apply to us (our own agent group, else "*"). */
export function parseRobots(txt) {
  const groups = [];
  let current = null;
  const sitemaps = [];
  for (const rawLine of String(txt).split(/\r?\n/)) {
    const line = rawLine.replace(/#.*/, '').trim();
    if (!line) continue;
    const idx = line.indexOf(':');
    if (idx < 0) continue;
    const field = line.slice(0, idx).trim().toLowerCase();
    const value = line.slice(idx + 1).trim();
    if (field === 'sitemap') {
      sitemaps.push(value);
    } else if (field === 'user-agent') {
      if (!current || current.rules.length || current.crawlDelay != null) {
        current = { agents: [], rules: [], crawlDelay: null };
        groups.push(current);
      }
      current.agents.push(value.toLowerCase());
    } else if (current && (field === 'allow' || field === 'disallow')) {
      current.rules.push({ allow: field === 'allow', path: value });
    } else if (current && field === 'crawl-delay') {
      const n = Number(value);
      if (Number.isFinite(n)) current.crawlDelay = n;
    }
  }
  const ours = groups.find((g) => g.agents.some((a) => a !== '*' && 'adasket-indexer'.includes(a)));
  const star = groups.find((g) => g.agents.includes('*'));
  const g = ours || star || { rules: [], crawlDelay: null };
  return { rules: g.rules, crawlDelay: g.crawlDelay, sitemaps };
}

function patternToRegex(path) {
  const esc = path.replace(/[.+?^${}()|[\]\\]/g, '\\$&').replace(/\*/g, '.*');
  return new RegExp('^' + (esc.endsWith('\\$') ? esc.slice(0, -2) + '$' : esc));
}

/** Longest matching rule wins; ties go to Allow (Google's documented behaviour). */
export function robotsAllows(robots, pathWithQuery) {
  let best = null;
  for (const r of robots.rules) {
    if (r.path === '') continue; // "Disallow:" with no path allows everything
    if (patternToRegex(r.path).test(pathWithQuery)) {
      if (!best || r.path.length > best.path.length || (r.path.length === best.path.length && r.allow)) best = r;
    }
  }
  return !best || best.allow;
}

export async function loadRobots(origin) {
  if (robotsCache.has(origin)) return robotsCache.get(origin);
  let robots;
  try {
    const txt = await getText(origin + '/robots.txt', { retries: 1 });
    robots = parseRobots(txt);
  } catch (err) {
    // A missing robots.txt (404) means no restrictions; any other failure means we stay out.
    robots = err instanceof HttpError && err.status === 404
      ? { rules: [], crawlDelay: null, sitemaps: [] }
      : { rules: [{ allow: false, path: '/' }], crawlDelay: null, sitemaps: [], unreachable: true };
  }
  robotsCache.set(origin, robots);
  return robots;
}
