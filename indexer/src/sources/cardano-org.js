// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
// cardano.org/apps: the official community portal's curated list of apps running on
// mainnet, read straight from its open-source repo (Apache-2.0), plus the 30-day
// on-chain transaction counts the portal publishes alongside it.

import { getText, getJson } from '../http.js';
import { cleanText, nameKey } from '../util.js';

export const meta = {
  id: 'cardano-org',
  label: 'cardano.org Apps directory',
  homepage: 'https://cardano.org/apps',
  method: 'Open-source data files on GitHub (cardano-foundation/cardano-org)',
};

const RAW = 'https://raw.githubusercontent.com/cardano-foundation/cardano-org/HEAD/src/data';

const STRING = String.raw`"(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'|\x60(?:[^\x60\\]|\\.)*\x60`;

function unquote(lit) {
  if (lit == null) return null;
  const t = lit.trim();
  if (t === 'null' || t === 'undefined') return null;
  if (t === 'true') return true;
  if (t === 'false') return false;
  if (/^["'`]/.test(t)) return t.slice(1, -1).replace(/\\(["'`\\])/g, '$1').replace(/\\n/g, ' ');
  return t;
}

/** Split the Showcases array into its top-level { ... } objects without running the file. */
function topLevelObjects(src) {
  const out = [];
  let depth = 0;
  let start = -1;
  const re = new RegExp(`${STRING}|//[^\\n]*|/\\*[\\s\\S]*?\\*/|[{}]`, 'g');
  for (let m; (m = re.exec(src)); ) {
    const tok = m[0];
    if (tok === '{') {
      if (depth === 0) start = m.index;
      depth++;
    } else if (tok === '}') {
      depth--;
      if (depth === 0 && start >= 0) out.push(src.slice(start, m.index + 1));
    }
  }
  return out;
}

function field(obj, name) {
  const m = new RegExp(`(?:^|[\\s,{])${name}\\s*:\\s*(${STRING}|null|true|false)`, 'm').exec(obj);
  return m ? unquote(m[1]) : null;
}

function arrayField(obj, name) {
  const m = new RegExp(`(?:^|[\\s,{])${name}\\s*:\\s*\\[([^\\]]*)\\]`, 'm').exec(obj);
  if (!m) return [];
  return [...m[1].matchAll(new RegExp(STRING, 'g'))].map((x) => unquote(x[0]));
}

/** Parse src/data/apps.js as text. We never execute code downloaded from the internet. */
export function parseAppsJs(src) {
  const start = src.indexOf('export const Showcases');
  if (start < 0) throw new Error('cardano-org: Showcases array not found in apps.js');
  const open = src.indexOf('[', start);
  let depth = 0;
  let end = open;
  const re = new RegExp(`${STRING}|//[^\\n]*|/\\*[\\s\\S]*?\\*/|[\\[\\]]`, 'g');
  re.lastIndex = open;
  for (let m; (m = re.exec(src)); ) {
    if (m[0] === '[') depth++;
    else if (m[0] === ']' && --depth === 0) {
      end = m.index;
      break;
    }
  }
  return topLevelObjects(src.slice(open + 1, end))
    .map((o) => ({
      title: field(o, 'title'),
      description: field(o, 'description'),
      tagline: field(o, 'tagline'),
      website: field(o, 'website'),
      source: field(o, 'source'),
      category: field(o, 'category'),
      properties: arrayField(o, 'properties'),
      maintainerPick: field(o, 'maintainerPick') === true,
    }))
    .filter((a) => a.title && a.website);
}

export function attachTxStats(apps, stats) {
  const byKey = new Map();
  for (const s of stats?.appStats || []) {
    for (const k of [nameKey(s.displayName), nameKey(s.label)]) if (k && !byKey.has(k)) byKey.set(k, s);
  }
  return apps.map((a) => {
    const s = byKey.get(nameKey(a.title));
    return { ...a, txCount30d: s ? Number(s.txCount) || 0 : null, txRank: s ? s.rank ?? null : null };
  });
}

export function toRecords(apps, stats) {
  const window = stats?.metadata?.reportingWindow || null;
  return attachTxStats(apps, stats).map((a) => ({
    source: 'cardano-org',
    name: a.title,
    website: a.website,
    description: cleanText(a.description || a.tagline),
    category: a.category,
    url: 'https://cardano.org/apps',
    github: a.source && /github\.com/.test(a.source) ? a.source : null,
    openSource: a.properties.includes('opensource'),
    onMainnet: true, // the portal lists only apps running on mainnet today
    maintainerPick: a.maintainerPick,
    metrics: a.txCount30d == null ? {} : { txCount30d: a.txCount30d, txWindow: window },
  }));
}

export async function fetchAll() {
  const [src, stats] = await Promise.all([
    getText(`${RAW}/apps.js`),
    getJson(`${RAW}/tx-stats.json`).catch(() => null),
  ]);
  return toRecords(parseAppsJs(src), stats);
}
