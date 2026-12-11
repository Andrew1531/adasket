#!/usr/bin/env node
// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
// ADASKET indexer: collect → merge → score → write JSON feeds for adasket.net.
//
//   node src/run.js                         every source
//   node src/run.js --only catalyst,defillama
//   node src/run.js --skip cardanocube,builtoncardano
//   node src/run.js --max-pages 50          cap the page-reading sources
//   node src/run.js --from-cache            rebuild feeds from data/raw without fetching
//   node src/run.js --dry                   fetch and report, write nothing
//
// Output (repo root /data, served by GitHub Pages at adasket.net/data/...):
//   data/projects.json     every Cardano project found, merged across sources
//   data/scoreboard.json   projects that applied for community funding, ranked by stage
//   data/sources.json      what each source returned this run
//   data/raw/<source>.json last good copy per source (used if a source is down)

import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

import * as catalyst from './sources/catalyst.js';
import * as cardanoOrg from './sources/cardano-org.js';
import * as adastack from './sources/adastack.js';
import * as essential from './sources/essential-cardano.js';
import * as defillama from './sources/defillama.js';
import * as cardanocube from './sources/cardanocube.js';
import * as builtoncardano from './sources/builtoncardano.js';
import * as keyed from './sources/keyed.js';
import { mergeRecords } from './merge.js';
import { buildScoreboard, scoreProjects, slimEntry, WEIGHTS } from './score.js';
import { nowIso } from './util.js';

const SOURCES = [catalyst, cardanoOrg, adastack, essential, defillama, cardanocube, builtoncardano];
// Sites without an API are read only after their owners say yes (see README). Turn on with --with-pages
// or INDEXER_PAGE_SOURCES=1.
const PAGE_SOURCES = ['cardanocube', 'builtoncardano'];

function parseArgs(argv) {
  const args = { only: null, skip: [], maxPages: undefined, fromCache: false, dry: false, out: null, withPages: process.env.INDEXER_PAGE_SOURCES === '1' };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--only') args.only = argv[++i].split(',');
    else if (a === '--skip') args.skip = argv[++i].split(',');
    else if (a === '--max-pages') args.maxPages = Number(argv[++i]);
    else if (a === '--from-cache') args.fromCache = true;
    else if (a === '--dry') args.dry = true;
    else if (a === '--with-pages') args.withPages = true;
    else if (a === '--out') args.out = argv[++i];
    else if (a === '--help' || a === '-h') {
      console.log(readFileSyncHelp());
      process.exit(0);
    } else throw new Error(`Unknown option ${a}`);
  }
  return args;
}

function readFileSyncHelp() {
  return 'Usage: node src/run.js [--only ids] [--skip ids] [--with-pages] [--max-pages n] [--from-cache] [--dry] [--out dir]\nSources: ' +
    SOURCES.map((s) => s.meta.id).join(', ');
}

async function readJson(path) {
  try {
    return JSON.parse(await readFile(path, 'utf8'));
  } catch {
    return null;
  }
}

async function writeJson(path, data) {
  await mkdir(dirname(path), { recursive: true });
  await writeFile(path, JSON.stringify(data, null, 1) + '\n');
}

export async function main(argv = process.argv.slice(2)) {
  const args = parseArgs(argv);
  const here = dirname(fileURLToPath(import.meta.url));
  const outDir = resolve(args.out || join(here, '..', '..', 'data'));
  const rawDir = join(outDir, 'raw');
  const log = (m) => console.log(m);

  const selected = SOURCES.filter((s) => (!args.only || args.only.includes(s.meta.id)) && !args.skip.includes(s.meta.id) &&
    (args.withPages || (args.only && args.only.includes(s.meta.id)) || !PAGE_SOURCES.includes(s.meta.id)));
  const report = [];
  const all = [];

  for (const src of SOURCES) {
    const id = src.meta.id;
    const cachePath = join(rawDir, `${id}.json`);
    const cached = await readJson(cachePath);
    const entry = { ...src.meta, state: null, records: 0, fetchedAt: null, error: null };

    if (!selected.includes(src) || args.fromCache) {
      if (cached) {
        all.push(...cached.records);
        Object.assign(entry, { state: 'cached', records: cached.records.length, fetchedAt: cached.fetchedAt });
      } else {
        entry.state = PAGE_SOURCES.includes(id) && !args.withPages ? 'off (waiting for permission, see README)' : 'skipped';
      }
      report.push(entry);
      continue;
    }

    log(`→ ${src.meta.label}`);
    const t0 = Date.now();
    try {
      const records = await src.fetchAll({ log, maxPages: args.maxPages });
      if (!records.length) throw new Error('returned 0 records');
      const fetchedAt = nowIso();
      if (!args.dry) await writeJson(cachePath, { source: id, fetchedAt, records });
      all.push(...records);
      Object.assign(entry, { state: 'ok', records: records.length, fetchedAt });
      log(`  ✓ ${records.length} records in ${Math.round((Date.now() - t0) / 1000)}s`);
    } catch (err) {
      entry.error = err.message;
      if (cached) {
        all.push(...cached.records);
        Object.assign(entry, { state: 'stale (fetch failed, using last good copy)', records: cached.records.length, fetchedAt: cached.fetchedAt });
      } else {
        entry.state = 'failed';
      }
      log(`  ✗ ${err.message}${cached ? ' — using last good copy' : ''}`);
    }
    report.push(entry);
  }
  for (const k of keyed.status()) report.push({ id: k.id, label: k.label, homepage: k.homepage, state: k.state, records: 0 });

  const projects = scoreProjects(mergeRecords(all));
  const scoreboard = buildScoreboard(projects);
  const generatedAt = nowIso();
  const header = {
    generatedAt,
    generator: 'adasket-indexer 0.1 (https://github.com/Andrew1531/adasket/tree/main/indexer)',
    note: 'Collected from public sources. Not financial advice. Stages and scores are automatic drafts until reviewed.',
  };

  const counts = scoreboard.reduce((a, p) => ((a[p.stage] = (a[p.stage] || 0) + 1), a), {});
  log(`\n${projects.length} projects merged from ${all.length} records; ${scoreboard.length} applied for community funding ` +
    `(${Object.entries(counts).map(([k, v]) => `${k} ${v}`).join(', ') || 'none'})`);

  if (args.dry) return { projects, scoreboard, report };
  await writeJson(join(outDir, 'projects.json'), { ...header, count: projects.length, projects });
  await writeJson(join(outDir, 'scoreboard.json'), {
    ...header,
    rule: 'Every Cardano project that has publicly applied for community funding (Project Catalyst), ranked within its stage.',
    weights: WEIGHTS,
    count: scoreboard.length,
    byStage: counts,
    projects: scoreboard.map(slimEntry),
  });
  // One smaller file per stage, so the website can load a single tab quickly.
  for (const [stage, file] of [['Early Mainnet', 'early-mainnet'], ['Testnet', 'testnet'], ['Idea', 'idea']]) {
    const list = scoreboard.filter((p) => p.stage === stage).map(slimEntry);
    await writeJson(join(outDir, 'scoreboard', `${file}.json`), { ...header, stage, count: list.length, weights: WEIGHTS, projects: list });
  }
  // A small file for the website's front page: the top 25 of each stage, a few fields each.
  const tiny = (p) => ({
    rank: p.rankInStage, name: p.name, category: p.category ?? null, stage: p.stage,
    score: p.builderScore?.score ?? null, provisional: p.builderScore?.provisional ?? true,
    tx30d: p.metrics?.txCount30d ?? null, tvlUsd: p.metrics?.tvlUsd ?? null,
    funded: p.funding?.totals?.funded ?? 0, applied: p.funding?.totals?.applied ?? 0,
    website: p.links?.website ?? null,
  });
  const top = {};
  for (const stage of ['Early Mainnet', 'Testnet', 'Idea']) {
    top[stage] = scoreboard.filter((p) => p.stage === stage).slice(0, 25).map((p) => tiny(slimEntry(p)));
  }
  await writeJson(join(outDir, 'scoreboard', 'top.json'), { ...header, byStage: counts, weights: WEIGHTS, top });
  await writeJson(join(outDir, 'sources.json'), { generatedAt, sources: report });
  log(`Wrote ${outDir}/projects.json, scoreboard.json, sources.json`);
  return { projects, scoreboard, report };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main().catch((err) => {
    console.error(err);
    process.exit(1);
  });
}
