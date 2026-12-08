// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
// Built on Cardano: directory grouped by vertical (DeFi, gaming, developer tools...).
// No public API, so we read its public pages politely, like CardanoCube.
// The page pattern below is a first guess: run `node src/run.js --only builtoncardano
// --dry` once and adjust PAGE if it picks up articles instead of project pages.

import { readDirectory } from './sitemap-pages.js';

export const meta = {
  id: 'builtoncardano',
  label: 'Built on Cardano',
  homepage: 'https://www.builtoncardano.com',
  method: 'Polite page reading (robots.txt, sitemap, 2s+ between pages)',
};

const PAGE = /^\/(projects?|ecosystem|directory|dapps?|apps?)\/[a-z0-9][a-z0-9-]*\/?$/i;

export async function fetchAll({ log, maxPages } = {}) {
  return readDirectory({
    origin: 'https://www.builtoncardano.com',
    pagePattern: PAGE,
    source: 'builtoncardano',
    siteName: 'Built ?on ?Cardano',
    maxPages,
    log,
  });
}
