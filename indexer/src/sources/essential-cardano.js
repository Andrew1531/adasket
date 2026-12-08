// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
// Essential Cardano: the crowd-updated list started by Input Output, now kept by
// Intersect (Apache-2.0). It is a single Markdown file of "- [Name](url)" lines.
// Note: the list has not been updated since mid-2024, so it adds names, not freshness.

import { getText } from '../http.js';
import { isWebsite } from '../util.js';

export const meta = {
  id: 'essential-cardano',
  label: 'Essential Cardano',
  homepage: 'https://github.com/IntersectMBO/essential-cardano',
  method: 'Open-source Markdown file on GitHub',
};

const URL_ = 'https://raw.githubusercontent.com/IntersectMBO/essential-cardano/HEAD/essential-cardano-list.md';

// Sections that list projects. Learning material, stake pools and core organisations are skipped.
const KEEP = /oracle|startup|layer 2|deployment|defi|identity|decentrali[sz]ed (exchange|application)|payment|lending|incubator|game|miscellaneous|native token|stablecoin|wallet|metadata|calculator|infrastructure|audit|security|sidechain|abuse|project catalyst/i;
const STOP = /starting a stake pool|exploring stake pools|essential resources/i;

export function parseList(md) {
  const out = [];
  let section = null;
  let keep = false;
  for (const line of md.split(/\r?\n/)) {
    const h = /^(#{2,6})\s*(.+?)\s*#*\s*$/.exec(line);
    if (h) {
      section = h[2].replace(/[^\w &/()-]/g, '').trim();
      if (STOP.test(section)) break;
      keep = KEEP.test(section) && !/programming|haskell|rust|golang|plutus|marlowe|purescript|glow|python|developer resources|research|education|conference|standards/i.test(section);
      continue;
    }
    if (!keep) continue;
    for (const m of line.matchAll(/^\s*[-*]\s*\[([^\]]+)\]\((https?:[^)\s]+)\)/g)) {
      out.push({ name: m[1].trim(), url: m[2], section });
    }
  }
  return out;
}

export function toRecords(items) {
  return items.map((i) => {
    const catalyst = /project catalyst/i.test(i.section);
    return {
      source: 'essential-cardano',
      name: i.name.replace(/\s*[:(].*$/, '').trim() || i.name,
      website: isWebsite(i.url) ? i.url : null,
      description: null,
      category: i.section,
      url: 'https://github.com/IntersectMBO/essential-cardano/blob/main/essential-cardano-list.md',
      // Entries under "Project Catalyst Startups" applied for (and won) Catalyst funding.
      appliedForFunding: catalyst || undefined,
      fundingLink: catalyst && !isWebsite(i.url) ? i.url : undefined,
    };
  });
}

export async function fetchAll() {
  return toRecords(parseList(await getText(URL_)));
}
