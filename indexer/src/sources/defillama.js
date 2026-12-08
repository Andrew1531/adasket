// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
// DefiLlama: free, no-key public API. We keep only protocols that run on Cardano
// and record the value locked on Cardano specifically.

import { getJson } from '../http.js';

export const meta = {
  id: 'defillama',
  label: 'DefiLlama',
  homepage: 'https://defillama.com/chain/Cardano',
  method: 'Free public API (api.llama.fi)',
};

export function toRecords(protocols) {
  return protocols
    // Centralised exchanges hold ADA but aren't Cardano projects.
    .filter((p) => Array.isArray(p.chains) && p.chains.includes('Cardano') && !/^(CEX|Chain)$/i.test(p.category || ''))
    .map((p) => {
      const tvl = p.chainTvls?.Cardano ?? (p.chains.length === 1 ? p.tvl : null);
      return {
        source: 'defillama',
        name: p.name,
        website: p.url || null,
        description: p.description || null,
        category: p.category || null,
        url: p.slug ? `https://defillama.com/protocol/${p.slug}` : 'https://defillama.com/chain/Cardano',
        github: Array.isArray(p.github) && p.github[0] ? `https://github.com/${p.github[0]}` : null,
        twitter: p.twitter ? `https://x.com/${p.twitter}` : null,
        onMainnet: true,
        audits: p.audits != null ? Number(p.audits) || 0 : null,
        metrics: Number.isFinite(Number(tvl)) ? { tvlUsd: Math.round(Number(tvl)) } : {},
      };
    });
}

export async function fetchAll() {
  return toRecords(await getJson('https://api.llama.fi/protocols'));
}
