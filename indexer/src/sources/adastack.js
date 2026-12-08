// ADASKET · The Cardano Market · https://adasket.net
// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
// SPDX-License-Identifier: Apache-2.0
// ADAStack: open-source Cardano ecosystem explorer (MIT). Its whole project list
// lives in one JSON file, which also carries each team's GitHub link.

import { getJson } from '../http.js';

export const meta = {
  id: 'adastack',
  label: 'ADAStack',
  homepage: 'https://adastack.io',
  method: 'Open-source data file on GitHub (adastackio/adastack.io)',
};

const URL_ = 'https://raw.githubusercontent.com/adastackio/adastack.io/HEAD/data/builders.json';

// Tags that describe a project or product. Channels, blogs, news and guides are skipped.
const PROJECT_TAG = /(_dapp|^dapp$|wallet|marketplace|game|studio|dev_company|tools|explorer|oracle|bridge|stablecoin|launchpad|_metrics|tracker|audit_company)/;
const NOT_PROJECT_TAG = /(youtube|video|blog|news|newsletter|podcast|^info$|guide|official_link|discord|community|organization)/;

export function isProject(entry) {
  const tags = entry.tags || [];
  return tags.some((t) => PROJECT_TAG.test(t)) && !tags.every((t) => NOT_PROJECT_TAG.test(t));
}

function categoryFromTags(tags) {
  const specific = tags.find((t) => t !== 'dapp' && t !== 'tools');
  return (specific || tags[0] || '').replace(/_/g, ' ');
}

export function toRecords(list) {
  return list.filter(isProject).map((e) => ({
    source: 'adastack',
    name: e.name,
    website: e.website || null,
    description: null,
    category: categoryFromTags(e.tags || []),
    url: 'https://adastack.io',
    github: e.repoURL || e.teamGithubURL || null,
  }));
}

export async function fetchAll() {
  return toRecords(await getJson(URL_));
}
