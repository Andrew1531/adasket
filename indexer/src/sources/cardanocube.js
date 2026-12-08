// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
// CardanoCube: the largest visual directory (650+ projects, plus a "Graveyard" of
// discontinued ones). No public API, so we read its public project pages politely.
// Before relying on this in production, ask the CardanoCube team for permission or a
// data export (hello@cardanocube.io); their answer wins over anything in this file.

import { readDirectory } from './sitemap-pages.js';

export const meta = {
  id: 'cardanocube',
  label: 'CardanoCube',
  homepage: 'https://www.cardanocube.com',
  method: 'Polite page reading (robots.txt, sitemap, 2s+ between pages)',
};

// Project pages look like /projects/<slug>; listing pages are skipped.
const PAGE = /^\/projects\/(?!graveyard\b|latest\b|popular\b|new\b)[a-z0-9][a-z0-9-]*\/?$/i;

export async function fetchAll({ log, maxPages } = {}) {
  return readDirectory({
    origin: 'https://www.cardanocube.com',
    pagePattern: PAGE,
    source: 'cardanocube',
    siteName: 'Cardano ?Cube',
    // CardanoCube publishes no sitemap, so start from its project listings.
    seeds: ['https://www.cardanocube.com/projects', 'https://www.cardanocube.com/explore'],
    listPattern: /^\/(projects|explore|categories?)(\/[a-z0-9-]+)?\/?(\?page=\d+)?$/i,
    maxPages,
    log,
  });
}
