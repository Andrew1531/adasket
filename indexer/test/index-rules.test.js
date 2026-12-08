// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  PARAMS, checkRules, marketValues, realYield90d, healthChecks, selectMembers, boundedWeights, weigh, tradePlan, computeIndex,
} from '../src/index/rules.js';

const now = new Date('2026-12-04');
const full = (over = {}) => ({
  id: 'x', name: 'X', launchedAt: '2023-01-01', tx30d: 5000, tvlUsd: 2e6, nativeToken: true, stablecoin: false,
  tokenUtility: true, auditUrl: 'https://audit', lastCommitAt: '2026-11-20', dailyVolumeAda: 80_000, impact10kPct: 1,
  insidersDisclosed: true, vestingPublic: true, unlock90dPct: 1, circulatingSupply: 1e8, totalSupply: 1.5e8, priceUsd: 0.1,
  holdersRevenue90dUsd: 50_000, newTokens90d: 100_000, tokenFirstTradedAt: '2023-06-01', conflictOfInterest: false, ...over,
});
const close = (a, b, eps = 1e-9) => assert.ok(Math.abs(a - b) < eps, `${a} != ${b}`);

test('a platform that meets all eleven rules is eligible', () => {
  assert.equal(checkRules(full(), now).status, 'eligible');
});

test('each rule can fail on its own', () => {
  const cases = {
    1: { launchedAt: '2026-06-01' },
    2: { tx30d: 10, tvlUsd: 5 },
    3: { stablecoin: true },
    4: { tokenUtility: false },
    5: { auditUrl: '' },
    6: { lastCommitAt: '2026-01-01' },
    7: { impact10kPct: 3 },
    8: { vestingPublic: false },
    9: { unlock90dPct: 6 },
    10: { tokenFirstTradedAt: '2026-03-01' },
    11: { conflictOfInterest: true },
  };
  for (const [rule, over] of Object.entries(cases)) {
    const r = checkRules(full(over), now);
    assert.equal(r.status, 'fails', `rule ${rule}`);
    assert.deepEqual(r.failed, [Number(rule)]);
  }
});

test('rule 2 passes on TVL alone, and missing data means pending, not pass', () => {
  assert.equal(checkRules(full({ tx30d: 0, tvlUsd: 1e6 }), now).rules[2], true);
  const r = checkRules(full({ auditUrl: undefined, unlock90dPct: null }), now);
  assert.equal(r.status, 'pending');
  assert.deepEqual(r.missing, [5, 9]);
});

test('a conflicted token like BEEP always fails rule 11, whatever its data says', () => {
  const r = checkRules(full({ symbol: 'beep', conflictOfInterest: false }), now);
  assert.equal(r.rules[11], false);
  assert.equal(r.status, 'fails');
  assert.equal(checkRules(full({ conflictOfInterest: undefined }), now).status, 'pending');
});

test('free float, FDV and float-to-FDV', () => {
  const mv = marketValues(full());
  close(mv.freeFloatUsd, 1e7);
  close(mv.fdvUsd, 1.5e7);
  close(mv.floatToFdv, 2 / 3);
});

test('real yield = holder revenue minus the value of new tokens', () => {
  close(realYield90d(full()), 50_000 - 100_000 * 0.1); // 40,000
  assert.equal(realYield90d(full({ newTokens90d: null })), null);
});

test('health multipliers: positive yield x1.2, holder share x1.1, negative yield x0.8', () => {
  close(healthChecks(full()).multiplier, 1.2 * 1.1);
  close(healthChecks(full({ holdersRevenue90dUsd: 0, newTokens90d: 1e6 })).multiplier, 0.8);
  close(healthChecks(full({ holdersRevenue90dUsd: null, newTokens90d: null })).multiplier, 1);
});

test('a float under half of FDV caps the weight at 10%', () => {
  assert.equal(healthChecks(full({ totalSupply: 3e8 })).cap, 0.1);
  assert.equal(healthChecks(full()).cap, 0.3);
});

test('weights stay within 10%..30% and add up to 100%', () => {
  const w = boundedWeights([100, 1, 1, 1, 1], [0.3, 0.3, 0.3, 0.3, 0.3], 0.1);
  close(w.reduce((a, b) => a + b, 0), 1);
  close(w[0], 0.3);
  for (const x of w.slice(1)) close(x, 0.175);
  const v = boundedWeights([1, 1, 1, 1, 1000], [0.3, 0.3, 0.3, 0.3, 0.1], 0.1);
  close(v[4], 0.1); // capped by unlock overhang even though it is the biggest
  close(v.reduce((a, b) => a + b, 0), 1);
});

test('square-root weighting keeps the biggest project from dominating', () => {
  const mk = (id, ff) => ({ id, name: id, freeFloatUsd: ff, health: { multiplier: 1, cap: 0.3 } });
  const r = weigh([mk('a', 16e6), mk('b', 4e6), mk('c', 4e6), mk('d', 1e6), mk('e', 1e6)]);
  // sqrt: 4,2,2,1,1 -> a 40% -> capped at 30%, rest share 70% in 2:2:1:1
  close(r.members[0].shareOfMembers, 0.3);
  close(r.members[1].shareOfMembers, 0.7 * 2 / 6);
  close(r.members[3].shareOfMembers, 0.7 / 6);
  close(r.members[0].weight, 0.3 * 0.6); // 18% of the whole vault
  close(r.ada + r.members.reduce((a, m) => a + m.weight, 0), 1);
});

test('a newcomer replaces a member only when 20% bigger', () => {
  const c = (id, ff) => ({ id, status: 'eligible', freeFloatUsd: ff });
  const set = [c('a', 100), c('b', 90), c('c', 80), c('d', 70), c('e', 60), c('f', 70)];
  assert.ok(selectMembers(set, ['a', 'b', 'c', 'd', 'e']).every((m) => m.id !== 'f')); // 70 < 60 x 1.2
  set[5].freeFloatUsd = 73;
  assert.ok(selectMembers(set, ['a', 'b', 'c', 'd', 'e']).some((m) => m.id === 'f')); // 73 >= 72
});

test('rebalance trades never exceed 2% of DEX liquidity', () => {
  const t = tradePlan({ currentUsd: 10_000, targetUsd: 25_000, liquidityUsd: 100_000 });
  assert.equal(t.side, 'buy');
  assert.equal(t.maxPerTradeUsd, 2_000);
  assert.equal(t.trades, 8);
});

test('the full pipeline waits for five eligible platforms', () => {
  const four = ['a', 'b', 'c', 'd'].map((id, i) => full({ id, name: id, circulatingSupply: 1e8 * (i + 1) }));
  assert.equal(computeIndex(four, { now }).weights, null);
  const five = [...four, full({ id: 'e', name: 'e' })];
  const r = computeIndex(five, { now });
  assert.equal(r.members.length, PARAMS.members);
  close(r.weights.ada + r.weights.members.reduce((a, m) => a + m.weight, 0), 1);
});

test('helpers: protocol matching, 90-day sums and new tokens from history', async () => {
  const { matchProtocols, sumLastDays, newTokensFromHistory } = await import('../src/index/run-index.js');
  const protos = [{ name: 'Minswap DEX' }, { name: 'Minswap V2' }, { name: 'Liqwid' }];
  assert.equal(matchProtocols(protos, { name: 'Minswap' }).length, 2);
  const nowSec = Date.parse('2026-12-04') / 1000;
  const chart = [[nowSec - 100 * 86400, 5], [nowSec - 10 * 86400, 7], [nowSec - 86400, 3]];
  assert.equal(sumLastDays(chart, 90, nowSec), 10);
  const hist = { '2026-09-01': { tok: 1000 }, '2026-11-30': { tok: 1100 } };
  assert.equal(newTokensFromHistory(hist, 'tok', 1150, new Date('2026-12-04')), 150);
  assert.equal(newTokensFromHistory({ '2026-11-30': { tok: 1 } }, 'tok', 5, new Date('2026-12-04')), null);
});
