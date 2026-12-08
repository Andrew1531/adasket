// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
// Builds data/index.json: the Top 5 Index screen, rule checks, health checks and draft weights.
//
//   node src/index/run-index.js            fetch token data, then calculate
//   node src/index/run-index.js --offline  calculate from the last saved token data only
//
// Inputs:
//   data/index-inputs.json   the shortlist, plus facts checked by hand (audits, vesting, ...)
//   data/projects.json       usage numbers from the main indexer run
//   DefiLlama                token ids, and revenue paid to token holders (90 days)
//   CoinGecko                price, circulating / total / max supply
//   data/history/tokens.json daily supply snapshots, used to measure new tokens issued over 90 days

import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { getJson } from '../http.js';
import { computeIndex, PARAMS } from './rules.js';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../../..');
const DATA = join(ROOT, 'data');
const readJson = async (p, fallback) => JSON.parse(await readFile(p, 'utf8').catch(() => JSON.stringify(fallback)));
const writeJson = async (p, v) => {
  await mkdir(dirname(p), { recursive: true });
  await writeFile(p, JSON.stringify(v, null, 1) + '\n');
};
const norm = (s) => String(s || '').toLowerCase().replace(/[^a-z0-9]/g, '');

// Find the DefiLlama entries for a platform: by the names listed in the inputs, or its own name.
export function matchProtocols(protocols, platform) {
  const wanted = (platform.llama?.length ? platform.llama : [platform.name]).map(norm);
  return protocols.filter((p) => wanted.some((w) => norm(p.name) === w || norm(p.name).startsWith(w)));
}

// Sum the last `days` daily values of a DefiLlama chart ([[unixSeconds, value], ...]).
export function sumLastDays(chart, days, nowSec = Date.now() / 1000) {
  if (!Array.isArray(chart) || !chart.length) return null;
  const from = nowSec - days * 86400;
  return chart.filter(([t]) => t >= from).reduce((a, [, v]) => a + (Number(v) || 0), 0);
}

// New tokens issued over ~90 days, from saved daily circulating-supply snapshots.
export function newTokensFromHistory(history, geckoId, circulatingNow, today = new Date()) {
  const target = new Date(today.getTime() - 90 * 864e5).toISOString().slice(0, 10);
  const dates = Object.keys(history).filter((d) => d <= target && history[d]?.[geckoId] != null).sort();
  if (!dates.length) return null;
  const then = history[dates[dates.length - 1]][geckoId];
  // Only count if the oldest snapshot is at least 80 days old.
  if ((today - new Date(dates[dates.length - 1])) / 864e5 < 80) return null;
  return Math.max(0, circulatingNow - then);
}

async function fetchTokenData(platforms, log) {
  const protocols = await getJson('https://api.llama.fi/protocols');
  const out = {};
  for (const p of platforms) {
    const matches = matchProtocols(protocols, p);
    const geckoId = p.geckoId || matches.map((m) => m.gecko_id).find(Boolean) || null;
    // Fees are reported per parent protocol when one exists ("parent#minswap" -> "minswap").
    const parent = matches.map((m) => m.parentProtocol).find(Boolean);
    const slug = p.llamaSlug || (parent ? parent.replace(/^parent#/, '') : matches[0]?.slug) || null;
    out[p.id] = { geckoId, llamaSlug: slug, holdersRevenue90dUsd: null };
    if (slug) {
      try {
        const fees = await getJson(`https://api.llama.fi/summary/fees/${encodeURIComponent(slug)}?dataType=dailyHoldersRevenue`, { retries: 1 });
        out[p.id].holdersRevenue90dUsd = sumLastDays(fees.totalDataChart, 90);
      } catch {
        log(`  no holder-revenue data for ${p.name} (${slug})`);
      }
    }
  }
  const ids = [...new Set(Object.values(out).map((o) => o.geckoId).filter(Boolean))];
  if (ids.length) {
    const markets = await getJson(`https://api.coingecko.com/api/v3/coins/markets?vs_currency=usd&ids=${ids.join(',')}&per_page=250`);
    const byId = Object.fromEntries(markets.map((m) => [m.id, m]));
    for (const o of Object.values(out)) {
      const m = byId[o.geckoId];
      if (!m) continue;
      Object.assign(o, {
        symbol: m.symbol?.toUpperCase(),
        priceUsd: m.current_price,
        // CoinGecko reports 0 when it doesn't know the circulating supply: treat that as unknown.
        circulatingSupply: m.circulating_supply > 0 ? m.circulating_supply : null,
        totalSupply: m.total_supply,
        maxSupply: m.max_supply,
        marketCapUsd: m.market_cap,
        fdvUsd: m.fully_diluted_valuation,
      });
    }
  }
  return out;
}

export async function main(argv = process.argv.slice(2), log = console.log) {
  const offline = argv.includes('--offline');
  const inputs = await readJson(join(DATA, 'index-inputs.json'), { platforms: [], current: [] });
  const projects = (await readJson(join(DATA, 'projects.json'), { projects: [] })).projects;
  const tokenPath = join(DATA, 'raw', 'tokens.json');
  const historyPath = join(DATA, 'history', 'tokens.json');
  let tokens = (await readJson(tokenPath, { tokens: {} })).tokens;
  if (!offline) {
    try {
      tokens = await fetchTokenData(inputs.platforms, log);
      await writeJson(tokenPath, { fetchedAt: new Date().toISOString(), tokens });
    } catch (e) {
      log(`  token data fetch failed (${e.message}); using the last saved copy`);
    }
  }

  // Keep one supply snapshot per day, for 120 days.
  const history = await readJson(historyPath, {});
  const today = new Date().toISOString().slice(0, 10);
  history[today] = Object.fromEntries(Object.values(tokens).filter((t) => t.geckoId && t.circulatingSupply != null).map((t) => [t.geckoId, t.circulatingSupply]));
  for (const d of Object.keys(history)) if ((Date.now() - new Date(d)) / 864e5 > 120) delete history[d];
  if (!offline) await writeJson(historyPath, history);

  const byName = new Map(projects.map((p) => [norm(p.name), p]));
  const platforms = inputs.platforms.map((p) => {
    const proj = byName.get(norm(p.project || p.name));
    const t = tokens[p.id] || {};
    const fromHistory = t.geckoId ? newTokensFromHistory(history, t.geckoId, t.circulatingSupply) : null;
    return {
      ...p,
      tx30d: proj?.metrics?.txCount30d ?? p.tx30d ?? null,
      tvlUsd: proj?.metrics?.tvlUsd ?? p.tvlUsd ?? null,
      ...t,
      newTokens90d: fromHistory ?? p.newTokens90d ?? null,
    };
  });

  const result = computeIndex(platforms, { current: inputs.current || [] });
  const rows = result.rows.map((r) => {
    const p = platforms.find((x) => x.id === r.id);
    return {
      ...r,
      symbol: p.symbol ?? null,
      priceUsd: p.priceUsd ?? null,
      tx30d: p.tx30d,
      tvlUsd: p.tvlUsd,
      holdersRevenue90dUsd: p.holdersRevenue90dUsd ?? null,
      newTokens90d: p.newTokens90d,
      sources: p.sources || {},
    };
  });
  await writeJson(join(DATA, 'index.json'), {
    generatedAt: new Date().toISOString(),
    disclaimer: 'Draft data screen following whitepaper section 5.3. Not a recommendation.',
    params: PARAMS,
    members: result.members,
    weights: result.weights,
    note: result.note,
    platforms: rows,
  });
  const counts = rows.reduce((a, r) => ((a[r.status] = (a[r.status] || 0) + 1), a), {});
  log(`Index: ${rows.length} platforms (${Object.entries(counts).map(([k, v]) => `${v} ${k}`).join(', ')}); ${result.note}`);
  return result;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main().catch((e) => {
    console.error(e);
    process.exit(1);
  });
}
