// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
// Market and usage trackers that need a paid API key. They stay switched off until a
// key is added as a GitHub Actions secret. Their endpoints are deliberately not guessed
// here: wire them up from the provider's own docs once you have an account.
//
//   DappRadar  - dapps on Cardano with unique active wallets and transactions
//                https://api-docs.dappradar.com   secret: DAPPRADAR_API_KEY
//   TapTools   - Cardano token markets, holders and volume (used later for the Index)
//                https://openapi.taptools.io      secret: TAPTOOLS_API_KEY
//
// DexHunter and the Minswap market are trading terminals for token prices. They matter
// for the Top 5 Index (price feeds), not for the project directory, so they are not here.

export const sources = [
  { id: 'dappradar', label: 'DappRadar', env: 'DAPPRADAR_API_KEY', homepage: 'https://dappradar.com/rankings/protocol/cardano' },
  { id: 'taptools', label: 'TapTools', env: 'TAPTOOLS_API_KEY', homepage: 'https://www.taptools.io' },
];

export function status(env = process.env) {
  return sources.map((s) => ({
    id: s.id,
    label: s.label,
    homepage: s.homepage,
    state: env[s.env] ? 'key found, adapter not built yet' : 'off (needs ' + s.env + ')',
  }));
}
