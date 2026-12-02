// Stage and Builder Score (whitepaper §8.4, draft).
//   Builder Score = 35% Build progress + 25% Traction + 20% Delivery record
//                 + 10% Capital efficiency + 10% Transparency − Penalties
// Only parts backed by public data are filled in. Missing parts stay null and the
// score is marked provisional, with "coverage" saying how much of the formula is real.
// Price is never an input.

export const WEIGHTS = { build: 35, traction: 25, delivery: 20, capital: 10, transparency: 10 };

/** Idea → Testnet → Early Mainnet, from evidence only. Always flagged for human review. */
export function stageOf(p) {
  const t = p.funding?.totals || {};
  if (p.onMainnet) return { stage: 'Early Mainnet', reason: 'Listed as live on mainnet, or has on-chain activity or value locked' };
  if (p.links?.github || t.milestonesDone > 0 || t.completed > 0) {
    return { stage: 'Testnet', reason: 'Public code or delivered milestones, no mainnet usage found yet' };
  }
  return { stage: 'Idea', reason: 'No public code, delivered milestones or mainnet usage found yet' };
}

function percentileRanks(values) {
  // values: Map id -> number. Returns Map id -> 0..100 (share of others it beats).
  const entries = [...values.entries()].sort((a, b) => a[1] - b[1]);
  const out = new Map();
  const n = entries.length;
  entries.forEach(([id, v], i) => {
    let j = i;
    while (j + 1 < n && entries[j + 1][1] === v) j++;
    out.set(id, n === 1 ? 100 : Math.round(((i + j) / 2 / (n - 1)) * 100));
  });
  return out;
}

export function scoreProjects(projects) {
  // Traction: rank each project's on-chain usage against the others that have data.
  const tx = new Map();
  const tvl = new Map();
  for (const p of projects) {
    if (p.metrics?.txCount30d != null) tx.set(p.id, Math.log10(1 + p.metrics.txCount30d));
    if (p.metrics?.tvlUsd != null) tvl.set(p.id, Math.log10(1 + p.metrics.tvlUsd));
  }
  const txRank = percentileRanks(tx);
  const tvlRank = percentileRanks(tvl);

  return projects.map((p) => {
    const t = p.funding?.totals || {};
    const parts = { build: null, traction: null, delivery: null, capital: null, transparency: null };
    const notes = [];

    if (t.milestonesTotal > 0) parts.build = Math.round((100 * t.milestonesDone) / t.milestonesTotal);
    else if (t.funded > 0) parts.build = Math.round((100 * t.completed) / t.funded);
    else notes.push('Build progress: no funded milestones yet');

    const tr = [txRank.get(p.id), tvlRank.get(p.id)].filter((v) => v != null);
    if (tr.length) parts.traction = Math.max(...tr);
    else notes.push('Traction: no public on-chain usage data found');

    const ended = (p.funding?.proposals || []).filter((x) => x.funded && /complet|closed|abandon|cancel|terminat|over/i.test(String(x.status || '')));
    if (ended.length) parts.delivery = Math.round((100 * ended.filter((x) => /complet/i.test(x.status)).length) / ended.length);
    else notes.push('Delivery record: no finished funded proposals yet');

    notes.push('Capital efficiency: needs manual review of outputs vs. funds received');

    parts.transparency = (p.links?.github ? 50 : 0) + (p.openSource ? 50 : 0);

    let weighted = 0;
    let covered = 0;
    for (const [k, w] of Object.entries(WEIGHTS)) {
      if (parts[k] != null) {
        weighted += parts[k] * w;
        covered += w;
      }
    }
    notes.push('Penalties: not applied yet (needs milestone due dates and update history)');

    const { stage, reason } = stageOf(p);
    return {
      ...p,
      stage,
      stageReason: reason,
      stageReviewed: false,
      builderScore: {
        provisional: true,
        // Transparency alone (10%) is too thin to rank on, so no score until real progress data exists.
        score: covered > WEIGHTS.transparency ? Math.round(weighted / covered) : null,
        coverage: covered, // percent of the formula backed by data
        parts,
        penalties: null,
        notes,
      },
    };
  });
}

/** The Scoreboard: every project that has applied for community funding, ranked within its stage. */
export function buildScoreboard(scored) {
  const order = { 'Early Mainnet': 0, Testnet: 1, Idea: 2 };
  const list = scored
    .filter((p) => p.funding?.appliedForFunding)
    .sort((a, b) => order[a.stage] - order[b.stage] || (b.builderScore.score ?? -1) - (a.builderScore.score ?? -1) || a.name.localeCompare(b.name));
  const counters = {};
  return list.map((p) => {
    counters[p.stage] = (counters[p.stage] || 0) + 1;
    return { rankInStage: counters[p.stage], ...p };
  });
}
