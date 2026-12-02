// Project Catalyst proposals, from the free public Catalyst Explorer API
// (https://www.catalystexplorer.com/api/v1, open source, no key needed).
// Every project that has applied for community funding appears here, which is
// exactly the rule for the ADASKET Builder Scoreboard.

import { getJson } from '../http.js';
import { cleanText, isWebsite, nameKey, parseUrl, siteKey } from '../util.js';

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
  const total = Number(schedule.milestone_count) || list.length || 0;
  let done = list.filter((m) => DONE.test(String(m.status || '')) || Number(m.completion_percent) >= 100).length;
  if (!list.length && Number.isFinite(Number(schedule.completion_rate)) && total) {
    done = Math.round((Number(schedule.completion_rate) / 100) * total);
  }
  return {
    total,
    done,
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
  const websiteRaw = p.website || (Array.isArray(p.links) ? p.links.map((l) => l.link).find(isWebsite) : null);
  const website = isWebsite(websiteRaw) ? parseUrl(websiteRaw).href : null;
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
    updatedAt: p.updated_at || null,
  };
}

/** Group proposals that belong to the same project (same website, else same name). */
export function toRecords(proposals) {
  const groups = new Map();
  for (const pr of proposals) {
    const key = (pr.website && 'site:' + siteKey(pr.website)) || 'name:' + (nameKey(pr.projectName) || pr.id);
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(pr);
  }
  return [...groups.values()].map((list) => {
    list.sort((a, b) => String(b.fundedAt || b.updatedAt || '').localeCompare(String(a.fundedAt || a.updatedAt || '')));
    const head = list[0];
    return {
      source: 'catalyst',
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
    const url = `${BASE}?per_page=${PER_PAGE}&page=${page}&include=fund,campaign,schedule.milestones,links&sort=-created_at`;
    const body = await getJson(url, { delayMs: 1200 });
    for (const p of body.data || []) proposals.push(mapProposal(p));
    lastPage = Number(body.meta?.last_page) || (body.links?.next ? page + 1 : page);
    if (page === 1) log(`  catalyst: ${body.meta?.total ?? '?'} proposals across ${lastPage} pages`);
    page++;
  } while (page <= lastPage && page <= maxPages);
  return toRecords(proposals);
}
