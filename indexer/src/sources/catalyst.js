// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
// Project Catalyst proposals, from the free public Catalyst Explorer API
// (https://www.catalystexplorer.com/api/v1, open source, no key needed).
// Every project that has applied for community funding appears here, which is
// exactly the rule for the ADASKET Builder Scoreboard.

import { getJson } from '../http.js';
import { cleanText, isHomepage, isWebsite, nameKey, parseUrl, siteKey } from '../util.js';

export const meta = {
  id: 'catalyst',
  label: 'Project Catalyst (via Catalyst Explorer)',
  homepage: 'https://www.catalystexplorer.com',
  method: 'Public REST API',
};

const BASE = 'https://www.catalystexplorer.com/api/v1/proposals';
const PER_PAGE = 60; // the API's maximum

const text = (v) => (v && typeof v === 'object' ? v.en ?? Object.values(v)[0] : v);

/**
 * The API documents amounts in lovelace, but older funds were priced in USD and some
 * rows hold whole ADA. Anything above 10 billion is treated as lovelace (no single
 * proposal has asked for 10 billion ADA or USD).
 */
export function normalizeAmount(value, currency) {
  const n = Number(value);
  if (!Number.isFinite(n) || n <= 0) return n === 0 ? 0 : null;
  if (String(currency || 'ADA').toUpperCase().includes('ADA') && n >= 1e10) return Math.round(n / 1e6);
  return n;
}

const DONE = /complet|approv|accept|paid|done|signed|closed/i;

export function summarizeMilestones(schedule) {
  if (!schedule) return null;
  const list = Array.isArray(schedule.milestones) ? schedule.milestones : [];
  // A milestone can appear several times (resubmissions), so count distinct milestone numbers.
  const byNumber = new Map();
  list.forEach((m, i) => {
    const n = m.milestone ?? `row${i}`;
    const done = DONE.test(String(m.status || '')) || Number(m.completion_percent) >= 100;
    byNumber.set(n, Boolean(byNumber.get(n)) || done);
  });
  const total = Math.max(Number(schedule.milestone_count) || 0, byNumber.size);
  let done = [...byNumber.values()].filter(Boolean).length;
  if (!list.length && Number.isFinite(Number(schedule.completion_rate)) && total) {
    done = Math.round((Number(schedule.completion_rate) / 100) * total);
  }
  return {
    total,
    done: Math.min(done, total),
    onTrack: schedule.on_track ?? null,
    status: schedule.status ?? null,
    startedAt: schedule.started_at ?? null,
  };
}

/** Best guess at the project's name from a proposal title like "Acme: lending for farmers". */
export function projectNameFromTitle(title) {
  const t = cleanText(title, 200) || '';
  const cut = t.split(/\s[-–—|]\s|:\s/)[0].replace(/\s*\(.*?\)\s*$/, '').trim();
  return cut.length >= 3 && cut.length <= 60 ? cut : t.slice(0, 60);
}

export function mapProposal(p) {
  const title = cleanText(text(p.title), 240);
  const currency = p.currency || p.fund?.currency || null;
  const candidates = [p.website, ...(Array.isArray(p.links) ? p.links.map((l) => l.link) : [])];
  // Only real links (with http/https) count: bare words like "links.final" in a form field are not websites.
  const websiteRaw = candidates.find((c) => typeof c === 'string' && /^https?:\/\//i.test(c.trim()) && isHomepage(c));
  const website = websiteRaw ? parseUrl(websiteRaw).href : null;
  return {
    id: p.id,
    title,
    projectName: projectNameFromTitle(title),
    fund: text(p.fund?.title) || p.fund?.label || null,
    category: text(p.campaign?.title) || p.category || null,
    status: p.status || null, // e.g. complete, in_progress, over_budget, not_approved
    fundingStatus: p.funding_status || null,
    funded: Boolean(p.funded_at) || /funded|leftover/i.test(String(p.funding_status || '')),
    fundedAt: p.funded_at || null,
    currency,
    requested: normalizeAmount(p.amount_requested, currency),
    received: normalizeAmount(p.amount_received, currency),
    openSource: Boolean(p.opensource),
    website,
    link: p.link || (p.slug ? `https://www.catalystexplorer.com/proposals/${p.slug}` : null),
    milestones: summarizeMilestones(p.schedule),
    proposerId: p.user?.id ?? null,
    proposerName: cleanText(p.user?.name, 80),
    updatedAt: p.updated_at || null,
  };
}

/**
 * Group proposals into projects. Same website = same project. Without a website, the same
 * proposer's proposals are grouped when their project names match, so one person's
 * unrelated ideas stay separate.
 */
export function teamKey(pr) {
  if (pr.website) return 'site:' + siteKey(pr.website);
  const name = nameKey(pr.projectName) || 'p' + pr.id;
  return pr.proposerId != null ? `user:${pr.proposerId}:${name}` : `name:${name}`;
}

export function toRecords(proposals) {
  const groups = new Map();
  for (const pr of proposals) {
    const key = teamKey(pr);
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(pr);
  }
  return [...groups.entries()].map(([key, list]) => {
    list.sort((a, b) => String(b.fundedAt || b.updatedAt || '').localeCompare(String(a.fundedAt || a.updatedAt || '')));
    const head = list[0];
    return {
      source: 'catalyst',
      teamKey: key,
      name: head.projectName,
      website: list.map((p) => p.website).find(Boolean) || null,
      description: null,
      category: head.category,
      url: head.link,
      catalystProposals: list,
    };
  });
}

export async function fetchAll({ log = console.log, maxPages = Infinity } = {}) {
  const proposals = [];
  let page = 1;
  let lastPage = 1;
  do {
    const url = `${BASE}?per_page=${PER_PAGE}&page=${page}&include=fund,campaign,schedule.milestones,links,user&sort=-created_at`;
    const body = await getJson(url, { delayMs: 1200 });
    for (const p of body.data || []) proposals.push(mapProposal(p));
    lastPage = Number(body.meta?.last_page) || (body.links?.next ? page + 1 : page);
    if (page === 1) log(`  catalyst: ${body.meta?.total ?? '?'} proposals across ${lastPage} pages`);
    page++;
  } while (page <= lastPage && page <= maxPages);
  return toRecords(proposals);
}
