// Small helpers shared by every source adapter.

// Hosts where each subdomain belongs to a different owner, so the full host is the identity.
const SHARED_HOSTS = [
  'github.io', 'gitlab.io', 'vercel.app', 'netlify.app', 'pages.dev', 'web.app',
  'firebaseapp.com', 'herokuapp.com', 'gitbook.io', 'notion.site', 'medium.com',
  'substack.com', 'linktr.ee', 'carrd.co', 'webflow.io', 'wixsite.com', 'framer.website',
];

// Links that point at a social profile or a directory, never at the project's own site.
const NOT_A_WEBSITE = [
  'twitter.com', 'x.com', 'discord.gg', 'discord.com', 't.me', 'telegram.me', 'youtube.com',
  'youtu.be', 'medium.com', 'github.com', 'gitlab.com', 'linkedin.com', 'facebook.com',
  'instagram.com', 'reddit.com', 'tiktok.com', 'linktr.ee', 'ideascale.com', 'cardano.ideascale.com',
  'projectcatalyst.io', 'catalystexplorer.com', 'lidonation.com', 'cardanocube.com', 'cardanocube.io',
  'adastack.io', 'builtoncardano.com', 'defillama.com', 'dappradar.com', 'taptools.io',
  'google.com', 'docs.google.com', 'forms.gle', 'bit.ly',
];

export function parseUrl(raw) {
  if (!raw || typeof raw !== 'string') return null;
  let s = raw.trim();
  if (!s) return null;
  if (!/^https?:\/\//i.test(s)) s = 'https://' + s.replace(/^\/+/, '');
  try {
    const u = new URL(s);
    if (!u.hostname.includes('.')) return null;
    return u;
  } catch {
    return null;
  }
}

/** The part of a URL that identifies who owns the site, e.g. app.minswap.org -> minswap.org. */
export function siteKey(raw) {
  const u = parseUrl(raw);
  if (!u) return null;
  const host = u.hostname.toLowerCase().replace(/^www\./, '');
  for (const shared of SHARED_HOSTS) {
    if (host === shared) return null;
    if (host.endsWith('.' + shared)) return host;
  }
  const parts = host.split('.');
  if (parts.length <= 2) return host;
  const last2 = parts.slice(-2).join('.');
  // Country second-level domains such as co.uk, com.au, co.jp keep three labels.
  if (/^(co|com|net|org|gov|ac|edu)\.[a-z]{2}$/.test(last2)) return parts.slice(-3).join('.');
  return last2;
}

export function isWebsite(raw) {
  const key = siteKey(raw);
  if (!key) return false;
  return !NOT_A_WEBSITE.some((d) => key === d || key.endsWith('.' + d));
}

/** Loose name key: "Minswap DEX" and "minswap-dex" match; "The" and punctuation are ignored. */
export function nameKey(name) {
  if (!name) return null;
  const k = String(name)
    .normalize('NFKD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .replace(/\b(the|app|labs?|finance|protocol|network|io|official)\b/g, '')
    .replace(/[^a-z0-9]+/g, '');
  return k.length >= 3 ? k : null;
}

export function slugify(s) {
  return String(s || '')
    .normalize('NFKD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 80);
}

export function cleanText(s, max = 400) {
  if (s == null) return null;
  const t = String(s).replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim();
  if (!t) return null;
  return t.length > max ? t.slice(0, max - 1).trimEnd() + '…' : t;
}

export function decodeEntities(s) {
  if (s == null) return s;
  return String(s)
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(Number(n)))
    .replace(/&#x([0-9a-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16)))
    .replace(/&quot;/g, '"')
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&nbsp;/g, ' ')
    .replace(/&amp;/g, '&');
}

/** Map every source's own category words onto one short ADASKET list. */
export function normalizeCategory(raw) {
  const s = String(raw || '').toLowerCase();
  if (!s) return null;
  const rules = [
    [/aggregat/, 'DEX'],
    [/dex|swap|exchange|amm|trading|derivativ|perp/, 'DEX'],
    [/lend|borrow|cdp|loan|credit/, 'Lending'],
    [/stable/, 'Stablecoin'],
    [/oracle/, 'Oracle'],
    [/bridge|cross.?chain|layer.?2|l2|partner.?chain|sidechain|hydra/, 'Bridge & Layer 2'],
    [/wallet/, 'Wallet'],
    [/nft|collectib|mint|marketplace/, 'NFT'],
    [/game|gaming|metaverse|casino|gambl|prediction/, 'Gaming'],
    [/pay|ecommerce|merchant|commerce/, 'Payments'],
    [/identit|did|kyc|credential|handle|domain/, 'Identity'],
    [/dao|governance|voting|drep/, 'Governance'],
    [/analytic|explorer|metric|tracker|data|insight/, 'Analytics'],
    [/real.?world|rwa|supply.?chain|tokeniz|enterprise/, 'Real-world assets'],
    [/stak|pool|yield|liquid.?stak|ispo|launchpad|distribution|reward/, 'Staking & Launchpads'],
    [/ai\b|artificial|agent/, 'AI'],
    [/dev|tool|sdk|api|infra|library|node|storage|comput|indexer|oracle/, 'Infrastructure'],
    [/social|media|music|messag|chat|content/, 'Social & Media'],
    [/educat|learn|academy|guide/, 'Education'],
    [/defi|finance|financial/, 'DeFi'],
  ];
  for (const [re, label] of rules) if (re.test(s)) return label;
  return 'Other';
}

export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

export function nowIso() {
  return new Date().toISOString();
}
