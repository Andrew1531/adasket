// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
// Merge records from every source into one list of projects.
// Two records are the same project when they share a website, or when their names
// match and their websites don't contradict each other.

import { isWebsite, nameKey, normalizeCategory, parseUrl, siteKey, slugify } from './util.js';

const NAME_PRIORITY = ['cardano-org', 'defillama', 'cardanocube', 'adastack', 'builtoncardano', 'essential-cardano', 'catalyst'];
const DESC_PRIORITY = ['cardano-org', 'cardanocube', 'defillama', 'builtoncardano', 'adastack', 'essential-cardano', 'catalyst'];
const CAT_PRIORITY = ['cardano-org', 'defillama', 'adastack', 'cardanocube', 'builtoncardano', 'essential-cardano', 'catalyst'];

// Names too common to own other projects' titles.
const GENERIC = new Set(['cardano', 'catalyst', 'project', 'wallet', 'cardanofoundation', 'community', 'education', 'governance', 'marketplace', 'exchange', 'explorer', 'academy']);

const rank = (order, src) => {
  const i = order.indexOf(src);
  return i < 0 ? order.length : i;
};

class UnionFind {
  constructor(n) {
    this.parent = Array.from({ length: n }, (_, i) => i);
    this.sites = Array.from({ length: n }, () => new Set());
  }
  find(i) {
    while (this.parent[i] !== i) i = this.parent[i] = this.parent[this.parent[i]];
    return i;
  }
  union(a, b) {
    const ra = this.find(a);
    const rb = this.find(b);
    if (ra === rb) return;
    this.parent[rb] = ra;
    for (const s of this.sites[rb]) this.sites[ra].add(s);
  }
  compatible(a, b) {
    const sa = this.sites[this.find(a)];
    const sb = this.sites[this.find(b)];
    if (!sa.size || !sb.size) return true;
    for (const s of sa) if (sb.has(s)) return true;
    return false;
  }
}

function pick(records, order, getter) {
  const sorted = [...records].sort((a, b) => rank(order, a.source) - rank(order, b.source));
  for (const r of sorted) {
    const v = getter(r);
    if (v != null && v !== '') return v;
  }
  return null;
}

function fundingSummary(records) {
  const proposals = records.flatMap((r) => r.catalystProposals || []);
  const seen = new Set();
  const unique = proposals.filter((p) => (seen.has(p.id) ? false : seen.add(p.id)));
  const funded = unique.filter((p) => p.funded);
  const sum = (list, key, cur) =>
    list.filter((p) => String(p.currency || 'ADA').toUpperCase().includes(cur)).reduce((a, p) => a + (Number(p[key]) || 0), 0);
  const ms = funded.map((p) => p.milestones).filter(Boolean);
  const applied = unique.length > 0 || records.some((r) => r.appliedForFunding);
  return {
    appliedForFunding: applied,
    proposals: unique,
    links: records.map((r) => r.fundingLink).filter(Boolean),
    totals: {
      applied: unique.length,
      funded: funded.length,
      completed: funded.filter((p) => /complet/i.test(String(p.status || ''))).length,
      requestedAda: sum(unique, 'requested', 'ADA'),
      receivedAda: sum(funded, 'received', 'ADA'),
      requestedUsd: sum(unique, 'requested', 'USD'),
      receivedUsd: sum(funded, 'received', 'USD'),
      milestonesDone: ms.reduce((a, m) => a + (m.done || 0), 0),
      milestonesTotal: ms.reduce((a, m) => a + (m.total || 0), 0),
    },
  };
}

export function mergeRecords(records) {
  const uf = new UnionFind(records.length);
  const bySite = new Map();
  records.forEach((r, i) => {
    const sk = r.website && isWebsite(r.website) ? siteKey(r.website) : null;
    if (sk) {
      uf.sites[i].add(sk);
      if (bySite.has(sk)) uf.union(bySite.get(sk), i);
      else bySite.set(sk, i);
    }
  });
  // Names: directory records first, then Catalyst groups. A Catalyst group joins by name only a
  // project that a directory lists, so two unrelated teams with the same idea name stay apart.
  const byName = new Map();
  const hasDirectory = new Set();
  const order = records.map((r, i) => i).sort((a, b) => (records[a].source === 'catalyst') - (records[b].source === 'catalyst'));
  for (const i of order) {
    const r = records[i];
    const nk = nameKey(r.name);
    if (!nk) continue;
    if (!byName.has(nk)) byName.set(nk, []);
    for (const j of byName.get(nk)) {
      if (r.source === 'catalyst' && !hasDirectory.has(uf.find(j))) continue;
      if (uf.compatible(i, j)) {
        uf.union(j, i);
        break;
      }
    }
    if (r.source !== 'catalyst') hasDirectory.add(uf.find(i));
    byName.get(nk).push(i);
  }
  // Keep the "has a directory record" mark on whatever root each group ended up with.
  for (const i of order) if (records[i].source !== 'catalyst') hasDirectory.add(uf.find(i));

  // Second pass: a funding-only group, or a directory listing of one feature, whose name is a live
  // project's name plus more words ("GeroWallet - Bank API", "TapTools Token Volume") belongs to it.
  // A funding group with exactly that name joins too, even if it gave a different website.
  const live = new Map();
  records.forEach((r, i) => {
    const nk = nameKey(r.name);
    if (r.source !== 'catalyst' && r.onMainnet && nk && nk.length >= 6 && !GENERIC.has(nk)) live.set(nk, uf.find(i));
  });
  const idsOf = (r) => (r.catalystProposals || []).map((p) => p.proposerId).filter((id) => id != null);
  const proposers = new Map();
  records.forEach((r, i) => {
    const ids = idsOf(r);
    if (!ids.length) return;
    const root = uf.find(i);
    if (!proposers.has(root)) proposers.set(root, new Set());
    for (const id of ids) proposers.get(root).add(id);
  });
  const lead = (name) => String(name || '').normalize('NFKD').toLowerCase().split(/\s*[-–—:|｜(\[,]\s*|\s+(?:by|x|for|on)\s+/)[0];
  records.forEach((r, i) => {
    const root = uf.find(i);
    const nk = nameKey(r.name);
    if (!nk) return;
    let target = live.get(nk) ?? null;
    if (target == null) {
      const words = lead(r.name).split(/\s+/);
      for (let n = words.length - 1; n >= 1 && target == null; n--) {
        const k = nameKey(words.slice(0, n).join(' '));
        if (k && live.has(k)) target = live.get(k);
      }
      if (target == null) {
        const k = nameKey(lead(r.name));
        if (k && k !== nk && live.has(k)) target = live.get(k);
      }
    }
    if (target == null || uf.find(target) === root) return;
    // A longer title must not contradict the project's website, and names that start with
    // "Cardano" are too general to claim other titles.
    if (live.get(nk) == null) {
      const base = [...live].find(([, t]) => uf.find(t) === uf.find(target))?.[0] || '';
      if (base.startsWith('cardano') || !uf.compatible(target, i)) return;
      // When the project already has its own funding entries, a new title must come from the same proposer.
      const team = proposers.get(uf.find(target));
      if (team && team.size && idsOf(r).length && !idsOf(r).some((id) => team.has(id))) return;
    }
    uf.union(uf.find(target), i);
  });

  const groups = new Map();
  records.forEach((r, i) => {
    const root = uf.find(i);
    if (!groups.has(root)) groups.set(root, []);
    groups.get(root).push(r);
  });

  const usedIds = new Set();
  const projects = [];
  for (const recs of groups.values()) {
    const name = pick(recs, NAME_PRIORITY, (r) => r.name);
    const website = pick(recs, NAME_PRIORITY, (r) => (r.website && isWebsite(r.website) ? parseUrl(r.website).href : null));
    let id = slugify(name) || slugify(siteKey(website)) || 'project';
    for (let n = 2; usedIds.has(id); n++) id = `${slugify(name)}-${n}`;
    usedIds.add(id);

    const metrics = {};
    for (const r of recs) {
      const m = r.metrics || {};
      if (m.txCount30d != null) metrics.txCount30d = Math.max(metrics.txCount30d || 0, m.txCount30d);
      if (m.txWindow) metrics.txWindow = m.txWindow;
      if (m.tvlUsd != null) metrics.tvlUsd = Math.max(metrics.tvlUsd || 0, m.tvlUsd);
    }
    const rawCategory = pick(recs, CAT_PRIORITY, (r) => r.category);
    projects.push({
      id,
      name,
      description: pick(recs, DESC_PRIORITY, (r) => r.description),
      category: normalizeCategory(rawCategory),
      links: {
        website,
        github: pick(recs, NAME_PRIORITY, (r) => r.github),
        twitter: pick(recs, NAME_PRIORITY, (r) => r.twitter),
      },
      onMainnet: recs.some((r) => r.onMainnet) || (metrics.txCount30d || 0) > 0 || (metrics.tvlUsd || 0) > 0,
      openSource: recs.some((r) => r.openSource) || recs.some((r) => (r.catalystProposals || []).some((p) => p.openSource)),
      maintainerPick: recs.some((r) => r.maintainerPick) || undefined,
      metrics,
      funding: fundingSummary(recs),
      sources: [...new Map(recs.map((r) => [r.source + '|' + (r.url || ''), { id: r.source, url: r.url || null }])).values()],
    });
  }
  return projects.sort((a, b) => a.name.localeCompare(b.name));
}
