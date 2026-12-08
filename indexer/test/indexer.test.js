// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

import * as catalyst from '../src/sources/catalyst.js';
import * as cardanoOrg from '../src/sources/cardano-org.js';
import * as adastack from '../src/sources/adastack.js';
import * as essential from '../src/sources/essential-cardano.js';
import * as defillama from '../src/sources/defillama.js';
import { extractPage } from '../src/sources/sitemap-pages.js';
import { parseRobots, robotsAllows } from '../src/http.js';
import { mergeRecords } from '../src/merge.js';
import { scoreProjects, buildScoreboard } from '../src/score.js';
import { siteKey, isWebsite, nameKey, normalizeCategory } from '../src/util.js';

const fx = (f) => readFileSync(join(dirname(fileURLToPath(import.meta.url)), 'fixtures', f), 'utf8');

test('siteKey groups subdomains but keeps shared hosts apart', () => {
  assert.equal(siteKey('https://app.minswap.org/swap'), 'minswap.org');
  assert.equal(siteKey('www.liqwid.finance'), 'liqwid.finance');
  assert.equal(siteKey('https://acme.github.io/x'), 'acme.github.io');
  assert.equal(siteKey('https://shop.example.co.uk'), 'example.co.uk');
  assert.equal(isWebsite('https://twitter.com/foo'), false);
  assert.equal(isWebsite('http://ideascale.com/t/UM5UZBalo'), false);
  assert.equal(nameKey('Minswap Labs'), nameKey('minswap'));
  assert.equal(normalizeCategory('Dexs'), 'DEX');
  assert.equal(normalizeCategory('lending_dapp'), 'Lending');
});

test('robots.txt rules are obeyed', () => {
  const r = parseRobots('User-agent: *\nDisallow: /admin\nAllow: /admin/public\nCrawl-delay: 5\nSitemap: https://x.com/sitemap.xml');
  assert.equal(r.crawlDelay, 5);
  assert.deepEqual(r.sitemaps, ['https://x.com/sitemap.xml']);
  assert.equal(robotsAllows(r, '/projects/liqwid'), true);
  assert.equal(robotsAllows(r, '/admin/users'), false);
  assert.equal(robotsAllows(r, '/admin/public/page'), true);
  assert.equal(robotsAllows(parseRobots('User-agent: *\nDisallow: /'), '/anything'), false);
});

test('catalyst: amounts, milestones and grouping by website', () => {
  const body = JSON.parse(fx('catalyst-page.json'));
  const proposals = body.data.map(catalyst.mapProposal);
  assert.equal(proposals[0].requested, 120000); // lovelace -> ADA
  assert.equal(proposals[1].requested, 80000); // already whole ADA
  assert.equal(proposals[3].currency, 'USD');
  assert.deepEqual([proposals[0].milestones.done, proposals[0].milestones.total], [4, 4]);
  assert.deepEqual([proposals[1].milestones.done, proposals[1].milestones.total], [2, 5]);
  assert.equal(proposals[2].projectName, 'FarmTrace');
  const records = catalyst.toRecords(proposals);
  const minswap = records.find((r) => r.website && siteKey(r.website) === 'minswap.org');
  assert.equal(minswap.catalystProposals.length, 2);
});

test('cardano.org apps.js is parsed as text (never executed) and joined to tx stats', () => {
  const apps = cardanoOrg.parseAppsJs(fx('cardano-org-apps.js'));
  assert.ok(apps.length > 100, `expected 100+ apps, got ${apps.length}`);
  assert.ok(apps.every((a) => a.title && a.website));
  const recs = cardanoOrg.toRecords(apps, JSON.parse(fx('cardano-org-tx-stats.json')));
  const minswap = recs.find((r) => r.name === 'Minswap');
  assert.ok(minswap, 'Minswap should be listed');
  assert.ok(minswap.metrics.txCount30d > 0, 'Minswap should have transaction counts');
  assert.ok(recs.every((r) => r.onMainnet));
});

test('adastack keeps projects and drops channels and blogs', () => {
  const list = JSON.parse(fx('adastack-builders.json'));
  const recs = adastack.toRecords(list);
  assert.ok(recs.length > 300 && recs.length < list.length);
  assert.ok(recs.some((r) => r.name === 'Minswap'));
  assert.ok(!recs.some((r) => /youtube/i.test(r.category)));
});

test('essential cardano: project sections only, Catalyst startups flagged', () => {
  const items = essential.parseList(fx('essential-cardano-list.md'));
  assert.ok(items.length > 100);
  assert.ok(!items.some((i) => /stake pool|essential resources/i.test(i.section)));
  const recs = essential.toRecords(items);
  const liqwid = recs.find((r) => r.appliedForFunding && /liqwid/i.test(r.name));
  assert.ok(liqwid, 'Liqwid is listed under Project Catalyst Startups');
});

test('defillama keeps Cardano protocols only', () => {
  const recs = defillama.toRecords(JSON.parse(fx('defillama-protocols.json')));
  assert.deepEqual(recs.map((r) => r.name).sort(), ['Liqwid', 'Minswap']);
  assert.equal(recs.find((r) => r.name === 'Minswap').metrics.tvlUsd, 30000000);
});

test('directory pages: title, description and the real website link', () => {
  const info = extractPage(fx('directory-page.html'), 'https://www.cardanocube.com/projects/liqwid', { siteName: 'Cardano ?Cube' });
  assert.equal(info.title, 'Liqwid');
  assert.match(info.description, /non-custodial liquidity protocol/);
  assert.equal(siteKey(info.website), 'liqwid.finance');
  assert.match(info.github, /Liqwid-Labs/);
});

test('end to end: merge, stage, score and scoreboard', () => {
  const records = [
    ...catalyst.toRecords(JSON.parse(fx('catalyst-page.json')).data.map(catalyst.mapProposal)),
    ...cardanoOrg.toRecords(cardanoOrg.parseAppsJs(fx('cardano-org-apps.js')), JSON.parse(fx('cardano-org-tx-stats.json'))),
    ...adastack.toRecords(JSON.parse(fx('adastack-builders.json'))),
    ...essential.toRecords(essential.parseList(fx('essential-cardano-list.md'))),
    ...defillama.toRecords(JSON.parse(fx('defillama-protocols.json'))),
  ];
  const projects = scoreProjects(mergeRecords(records));
  const ids = new Set(projects.map((p) => p.id));
  assert.equal(ids.size, projects.length, 'ids are unique');

  const minswap = projects.filter((p) => p.links.website && siteKey(p.links.website) === 'minswap.org');
  assert.equal(minswap.length, 1, 'Minswap from 5 sources becomes one project');
  const m = minswap[0];
  assert.ok(m.sources.length >= 4);
  assert.equal(m.stage, 'Early Mainnet');
  assert.equal(m.funding.totals.applied, 2);
  assert.equal(m.funding.totals.milestonesDone, 6);
  assert.equal(m.funding.totals.milestonesTotal, 9);
  assert.equal(m.builderScore.parts.build, 67);
  assert.equal(m.builderScore.parts.delivery, 100);
  assert.ok(m.builderScore.parts.traction > 50);
  assert.equal(m.builderScore.parts.capital, null);
  assert.equal(m.builderScore.coverage, 90);

  const farm = projects.find((p) => p.name === 'FarmTrace');
  assert.equal(farm.stage, 'Idea');
  assert.equal(farm.funding.appliedForFunding, true);

  const board = buildScoreboard(projects);
  assert.ok(board.every((p) => p.funding.appliedForFunding), 'only projects that applied for funding');
  assert.ok(board.some((p) => p.name === 'FarmTrace'), 'unfunded applicants are listed too');
  assert.ok(!board.some((p) => p.name === 'Aave'));
  const stages = board.map((p) => p.stage);
  assert.deepEqual(stages, [...stages].sort((a, b) => ['Early Mainnet', 'Testnet', 'Idea'].indexOf(a) - ['Early Mainnet', 'Testnet', 'Idea'].indexOf(b)));
});

test('website detection skips forum threads, file names and email providers', async () => {
  const { isHomepage } = await import('../src/util.js');
  assert.equal(isHomepage('https://forum.cardano.org/t/some-thread/123'), false);
  assert.equal(isHomepage('https://cardano.org/'), false);
  assert.equal(isHomepage('node.js'), false);
  assert.equal(isHomepage('https://gmail.com/'), false);
  assert.equal(isHomepage('https://gamechanger.finance/'), true);
  assert.equal(isHomepage('https://minswap.org/blog/2024/some-post'), false);
});

test('milestones count each number once and never exceed the total', () => {
  const m = catalyst.summarizeMilestones({ milestone_count: 4, milestones: [
    { milestone: 1, status: 'completed' }, { milestone: 1, status: 'completed' },
    { milestone: 2, status: 'completed' }, { milestone: 2, status: 'pending' }, { milestone: 3, status: 'pending' } ] });
  assert.deepEqual([m.done, m.total], [2, 4]);
});

test('scores always stay between 0 and 100', () => {
  const [p] = scoreProjects([{ id: 'x', name: 'X', links: { github: 'g' }, openSource: true, metrics: {},
    funding: { proposals: [], totals: { milestonesDone: 9, milestonesTotal: 4, funded: 1, completed: 1 } } }]);
  assert.ok(p.builderScore.parts.build <= 100 && p.builderScore.score <= 100);
});

test('word-like hosts and exchanges are filtered out', async () => {
  const { isHomepage } = await import('../src/util.js');
  assert.equal(isHomepage('https://links.final/'), false);
  assert.equal(isHomepage('https://no.witness/'), false);
  assert.equal(isHomepage('https://www.splash.trade/'), true);
  assert.equal(isHomepage('https://dano.finance/'), true);
  const recs = defillama.toRecords([{ name: 'Binance CEX', category: 'CEX', chains: ['Cardano'], tvl: 1 }]);
  assert.equal(recs.length, 0);
});

test('sub-titled funding entries fold into the live project, unless their website disagrees', async () => {
  const { mergeRecords } = await import('../src/merge.js');
  const recs = [
    { source: 'cardano-org', name: 'Orcfax', website: 'https://orcfax.io', onMainnet: true },
    { source: 'catalyst', name: 'Orcfax Explorer', website: null, catalystProposals: [{ id: 'a' }] },
    { source: 'catalyst', name: 'Orcfax Fashion Line', website: 'https://fashionline.com', catalystProposals: [{ id: 'b' }] },
  ];
  const out = mergeRecords(recs);
  const projects = out.projects || out;
  assert.equal(projects.length, 2);
});
