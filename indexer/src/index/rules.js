// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
// Top 5 Index calculations, exactly as written in whitepaper section 5.3.
// Pure functions: no network, no files. Every number here is a draft parameter.

export const PARAMS = {
  minAgeMonths: 12, // rule 1
  minTx30d: 1000, // rule 2
  minTvlUsd: 1_000_000, // rule 2 (alternative)
  minDailyVolumeAda: 50_000, // rule 7
  maxImpactPct: 2, // rule 7: a 10,000 ADA trade moves the price by at most this
  maxUnlock90dPct: 5, // rule 9
  minTokenAgeMonths: 12, // rule 10: the token itself has traded this long
  conflictTokens: ['BEEP'], // rule 11: tokens tied to ADASKET's own people, never eligible
  serviceFeePerYear: 0.0025, // section 11: 0.25% a year; deposits and withdrawals are free
  serviceFeeCapPerYear: 0.005, // hard cap written into the contract
  members: 5,
  replaceBuffer: 0.2, // a newcomer must be 20% bigger than the member it replaces
  adaWeight: 0.4, // ADA staking base
  memberMax: 0.3, // of the member share
  memberMin: 0.1, // of the member share
  overhangFloatToFdv: 0.5, // below this, weight capped at overhangCap
  overhangCap: 0.1,
  realYieldUp: 1.2,
  realYieldDown: 0.8,
  holderShareBoost: 1.1,
  maxTradeOfLiquidity: 0.02, // a rebalance trade may use at most 2% of DEX liquidity
};

// Each rule answers true (pass), false (fail) or null (no data yet: must be checked).
export function checkRules(p, now = new Date(), P = PARAMS) {
  const months = p.launchedAt ? (now - new Date(p.launchedAt)) / (30.44 * 864e5) : null;
  const tokenMonths = p.tokenFirstTradedAt ? (now - new Date(p.tokenFirstTradedAt)) / (30.44 * 864e5) : null;
  const known = (v) => v !== undefined && v !== null;
  const listedConflict = P.conflictTokens.includes(String(p.symbol ?? '').toUpperCase());
  const rules = {
    1: known(months) ? months >= P.minAgeMonths : null,
    2: known(p.tx30d) || known(p.tvlUsd) ? (p.tx30d ?? 0) >= P.minTx30d || (p.tvlUsd ?? 0) >= P.minTvlUsd : null,
    3: known(p.nativeToken) ? p.nativeToken === true && !p.stablecoin : null,
    4: known(p.tokenUtility) ? p.tokenUtility === true : null,
    5: known(p.auditUrl) ? Boolean(p.auditUrl) : null,
    6: known(p.lastCommitAt) ? (now - new Date(p.lastCommitAt)) / 864e5 <= 90 : null,
    7: known(p.dailyVolumeAda) && known(p.impact10kPct)
      ? p.dailyVolumeAda >= P.minDailyVolumeAda && p.impact10kPct <= P.maxImpactPct
      : null,
    8: known(p.insidersDisclosed) && known(p.vestingPublic) ? p.insidersDisclosed && p.vestingPublic : null,
    9: known(p.unlock90dPct) ? p.unlock90dPct < P.maxUnlock90dPct : null,
    10: known(tokenMonths) ? tokenMonths >= P.minTokenAgeMonths : null,
    11: listedConflict ? false : known(p.conflictOfInterest) ? p.conflictOfInterest !== true : null,
  };
  const values = Object.values(rules);
  const status = values.includes(false) ? 'fails' : values.includes(null) ? 'pending' : 'eligible';
  return { rules, status, failed: keys(rules, false), missing: keys(rules, null) };
}
const keys = (o, v) => Object.entries(o).filter(([, x]) => x === v).map(([k]) => Number(k));

// Free-float value: circulating supply x price. FDV: total (or max) supply x price.
export function marketValues(p) {
  const freeFloatUsd = p.circulatingSupply != null && p.priceUsd != null ? p.circulatingSupply * p.priceUsd : p.marketCapUsd ?? null;
  const supply = p.maxSupply ?? p.totalSupply;
  const fdvUsd = supply != null && p.priceUsd != null ? supply * p.priceUsd : p.fdvUsd ?? null;
  const floatToFdv = freeFloatUsd != null && fdvUsd ? freeFloatUsd / fdvUsd : null;
  return { freeFloatUsd, fdvUsd, floatToFdv };
}

// Real yield over 90 days: revenue paid to holders minus the value of new tokens issued.
export function realYield90d(p) {
  if (p.holdersRevenue90dUsd == null || p.newTokens90d == null || p.priceUsd == null) return null;
  return p.holdersRevenue90dUsd - p.newTokens90d * p.priceUsd;
}

// Section 5.3.2: the health checks become multipliers and caps. Missing data is neutral (x1)
// but is reported, so it is never mistaken for a pass.
export function healthChecks(p, P = PARAMS) {
  const ry = realYield90d(p);
  const { floatToFdv } = marketValues(p);
  const realYield = ry == null ? 1 : ry > 0 ? P.realYieldUp : ry < 0 ? P.realYieldDown : 1;
  const holderShare = p.holdersRevenue90dUsd > 0 ? P.holderShareBoost : 1;
  const cap = floatToFdv != null && floatToFdv < P.overhangFloatToFdv ? P.overhangCap : P.memberMax;
  return {
    realYieldUsd: ry,
    multiplier: realYield * holderShare,
    parts: { realYield, holderShare },
    cap,
    floatToFdv,
    missing: [ry == null && 'realYield', p.holdersRevenue90dUsd == null && 'holderShare', floatToFdv == null && 'floatToFdv'].filter(Boolean),
  };
}

// Pick the members: eligible platforms ranked by free-float value. A current member keeps
// its place unless an outsider is at least 20% bigger than the smallest member it would replace.
export function selectMembers(candidates, current = [], P = PARAMS) {
  const ranked = candidates
    .filter((c) => c.status === 'eligible' && c.freeFloatUsd > 0)
    .sort((a, b) => b.freeFloatUsd - a.freeFloatUsd);
  let members = ranked.filter((c) => current.includes(c.id)).slice(0, P.members);
  for (const c of ranked) {
    if (members.includes(c)) continue;
    if (members.length < P.members) {
      members.push(c);
      continue;
    }
    const weakest = members.reduce((a, b) => (a.freeFloatUsd <= b.freeFloatUsd ? a : b));
    if (c.freeFloatUsd >= weakest.freeFloatUsd * (1 + P.replaceBuffer)) members = members.map((m) => (m === weakest ? c : m));
  }
  return members.sort((a, b) => b.freeFloatUsd - a.freeFloatUsd);
}

// Fit weights into [min, cap_i] while keeping their proportions where possible and summing to 1.
export function boundedWeights(raw, caps, min) {
  const n = raw.length;
  if (!n) return [];
  const lo = Array(n).fill(min);
  const hi = caps.map((c) => Math.max(c, min));
  if (lo.reduce((a, b) => a + b, 0) > 1 + 1e-12) throw new Error('minimum weights add up to more than 100%');
  if (hi.reduce((a, b) => a + b, 0) < 1 - 1e-12) throw new Error('caps add up to less than 100%');
  const w = Array(n).fill(null);
  for (let round = 0; round < n + 1; round++) {
    const free = w.map((x, i) => (x === null ? i : -1)).filter((i) => i >= 0);
    const fixed = w.reduce((a, x) => a + (x ?? 0), 0);
    const rawFree = free.reduce((a, i) => a + raw[i], 0);
    const share = (i) => (rawFree > 0 ? (raw[i] / rawFree) * (1 - fixed) : (1 - fixed) / free.length);
    // Fix caps first; only when nothing is over a cap, lift what is under the minimum.
    const over = free.filter((i) => share(i) > hi[i] + 1e-12);
    const under = over.length ? [] : free.filter((i) => share(i) < lo[i] - 1e-12);
    for (const i of over) w[i] = hi[i];
    for (const i of under) w[i] = lo[i];
    if (!over.length && !under.length) {
      for (const i of free) w[i] = share(i);
      break;
    }
  }
  return w;
}

// Section 5.3.3: square-root weights, health multipliers, caps, then the 40% ADA base.
export function weigh(members, P = PARAMS) {
  const raw = members.map((m) => Math.sqrt(m.freeFloatUsd) * m.health.multiplier);
  const caps = members.map((m) => Math.min(P.memberMax, m.health.cap));
  const shares = boundedWeights(raw, caps, P.memberMin);
  return {
    ada: P.adaWeight,
    members: members.map((m, i) => ({ id: m.id, name: m.name, shareOfMembers: shares[i], weight: shares[i] * (1 - P.adaWeight) })),
  };
}

// Section 5.3.4: how many rounds a rebalance needs when no trade may exceed 2% of DEX liquidity.
export function tradePlan({ currentUsd, targetUsd, liquidityUsd }, P = PARAMS) {
  const amount = Math.abs(targetUsd - currentUsd);
  const perTrade = liquidityUsd * P.maxTradeOfLiquidity;
  return {
    side: targetUsd > currentUsd ? 'buy' : targetUsd < currentUsd ? 'sell' : 'none',
    amountUsd: amount,
    maxPerTradeUsd: perTrade,
    trades: amount === 0 ? 0 : perTrade > 0 ? Math.ceil(amount / perTrade) : Infinity,
  };
}

// The whole pipeline for one run.
export function computeIndex(platforms, { current = [], now = new Date(), P = PARAMS } = {}) {
  const rows = platforms.map((p) => {
    const rules = checkRules(p, now, P);
    const mv = marketValues(p);
    const health = healthChecks(p, P);
    return { id: p.id, name: p.name, ...mv, ...rules, health };
  });
  const members = selectMembers(rows, current, P);
  const weights = members.length === P.members ? weigh(members, P) : null;
  return {
    params: P,
    rows,
    members: members.map((m) => m.id),
    weights,
    note: weights
      ? 'Draft calculation. Not a recommendation.'
      : `Only ${members.length} of ${P.members} platforms pass every rule so far; weights are calculated once five do.`,
  };
}
