#!/usr/bin/env python3
# ADASKET · The Cardano Market · https://adasket.net
# Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. SPDX-License-Identifier: Apache-2.0
"""Writes the static ADASKET website into the repo root.

Run from anywhere: python3 site/build.py
The nightly indexer workflow runs it after collecting data, so the project
pages, the rankings guide and the sitemap stay current.
"""
import html as _html
import json
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SITE = 'https://adasket.net'
PAGES = []  # (path, priority) for the sitemap

HEAD = '''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<!-- Google Tag Manager -->
<script>(function(w,d,s,l,i){{w[l]=w[l]||[];w[l].push({{'gtm.start':
new Date().getTime(),event:'gtm.js'}});var f=d.getElementsByTagName(s)[0],
j=d.createElement(s),dl=l!='dataLayer'?'&l='+l:'';j.async=true;j.src=
'https://www.googletagmanager.com/gtm.js?id='+i+dl;f.parentNode.insertBefore(j,f);
}})(window,document,'script','dataLayer','GTM-PS7DKT5S');</script>
<!-- End Google Tag Manager -->
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<meta name="description" content="{desc}">
<meta property="og:title" content="{title}">
<meta property="og:description" content="{desc}">
<meta property="og:image" content="https://adasket.net/assets/adasket-social-preview.png">
<meta property="og:url" content="https://adasket.net{path}">
<meta property="og:type" content="website">
<meta property="og:site_name" content="ADASKET">
<link rel="canonical" href="https://adasket.net{path}">
{extra}
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:site" content="@adasket_">
<meta name="theme-color" content="#002A5C">
<link rel="icon" href="/favicon.ico" sizes="32x32">
<link rel="apple-touch-icon" href="/assets/adasket-icon.png">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Outfit:wght@500;600;700&amp;family=Inter:wght@400;500;600;700&amp;display=swap" rel="stylesheet">
<link rel="stylesheet" href="/assets/site.css">
</head>
<body>
<!-- Google Tag Manager (noscript) -->
<noscript><iframe src="https://www.googletagmanager.com/ns.html?id=GTM-PS7DKT5S" height="0" width="0" style="display:none;visibility:hidden"></iframe></noscript>
<!-- End Google Tag Manager (noscript) -->
<!-- ADASKET · The Cardano Market · https://adasket.net · Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. SPDX-License-Identifier: Apache-2.0 -->
<a class="skip" href="#main">Skip to content</a>
'''

NAV = [('/', 'Home'), ('/top5.html', 'Top 5 Index'), ('/scoreboard.html', 'Scoreboard'),
       ('/proof-of-vault.html', 'Proof of Vault'), ('/testnet.html', 'Testnet'), ('/learn/', 'Learn'),
       ('/whitepaper.html', 'Whitepaper')]


def head(title, path, desc, extra='', priority=None):
    """The page head. Every page gets a canonical link; extra holds structured data."""
    if priority is not None:
        PAGES.append((path, priority))
    return HEAD.format(title=_html.escape(title, quote=True), path=path,
                       desc=_html.escape(desc, quote=True), extra=extra)


def ld(*objs):
    """Structured data (schema.org JSON-LD) for search engines."""
    out = ''
    for o in objs:
        out += '<script type="application/ld+json">' + json.dumps(o, ensure_ascii=False).replace('</', '<\\/') + '</script>\n'
    return out


def crumbs(*items):
    return {'@context': 'https://schema.org', '@type': 'BreadcrumbList', 'itemListElement': [
        {'@type': 'ListItem', 'position': i + 1, 'name': n, 'item': SITE + u} for i, (n, u) in enumerate(items)]}


ORG = {'@context': 'https://schema.org', '@type': 'Organization', '@id': SITE + '/#org', 'name': 'ADASKET',
       'alternateName': 'The Cardano Market', 'url': SITE + '/', 'logo': SITE + '/assets/adasket-icon.png',
       'email': 'hello@adasket.net', 'sameAs': ['https://x.com/adasket_', 'https://github.com/Andrew1531/adasket'],
       'parentOrganization': {'@type': 'Organization', 'name': 'LAD MEDIA', 'url': 'https://ladmedia.co'}}

with open(os.path.join(ROOT, 'data', 'scoreboard.json')) as _f:
    SB = json.load(_f)


def header(active, dark=False):
    cur = ' aria-current="page"'
    links = '\n'.join('<a href="%s"%s>%s</a>' % (h, cur if h == active else '', t) for h, t in NAV)
    btn = 'btn-light' if dark else 'btn-primary'
    return f'''<header class="site-header{' dark' if dark else ''}">
<div class="wrap">
<a class="brand" href="/"><img src="/assets/adasket-icon.png" alt=""><span>ADASKET</span></a>
<nav class="nav" aria-label="Main">
{links}
</nav>
<a class="btn {btn} btn-sm" href="/testnet.html#join">Join the testnet list</a>
</div>
</header>
<div class="notice" role="note"><div class="wrap"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="#B07A00" stroke-width="2" stroke-linecap="round" aria-hidden="true"><circle cx="12" cy="12" r="9"></circle><path d="M12 8v5M12 16h.01"></path></svg><span><strong>In development.</strong> Nothing is live and no deposits are accepted. There is no wallet to connect yet: anyone asking you to connect or send funds is not ADASKET.</span></div></div>
'''


FOOTER = '''<footer class="site-footer">
<div class="wrap">
<span>© 2026 LAD MEDIA · ADASKET is a project of <a href="https://ladmedia.co">LAD MEDIA</a> · adasket.net</span>
<span class="links"><a href="/projects/">Cardano projects</a><a href="/learn/">Learn</a><a href="/whitepaper.html">Whitepaper</a><a href="/privacy.html">Privacy</a><a href="/terms.html">Terms</a><a href="https://x.com/adasket_">X @adasket_</a><a href="https://github.com/Andrew1531/adasket">GitHub</a><a href="mailto:hello@adasket.net">hello@adasket.net</a></span>
<p class="fine">ADASKET is in development. Nothing here is financial advice. Crypto assets are volatile and can lose most or all of their value. Example numbers are marked as examples. The Builder Scoreboard and the candidate screen are drafts made automatically from public data. Official channels are listed above; anything claiming to be ADASKET elsewhere is not official. This website uses Google Analytics to count visits; it never sees your wallet or your funds. See the <a href="/privacy.html">Privacy Policy</a> and <a href="/terms.html">Terms of Use</a>.</p>
</div>
</footer>
<script src="/assets/site.js" defer></script>
</body>
</html>
'''

CHECK = '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" aria-hidden="true"><path d="M5 12l5 5 9-11"></path></svg>'


def icon(path):
    return f'<span class="icon"><svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">{path}</svg></span>'


I_SHIELD = '<path d="M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z"></path>'
I_KEY = '<circle cx="8" cy="15" r="4"></circle><path d="M11 12l9-9M17 6l3 3"></path>'
I_EXIT = '<path d="M14 4h6v16h-6M10 12h10M6 8l-4 4 4 4"></path>'
I_CODE = '<path d="M8 6l-6 6 6 6M16 6l6 6-6 6"></path>'
I_WALLET = '<rect x="3" y="6" width="18" height="13" rx="2"></rect><path d="M16 13h2M3 10h18"></path>'
I_CHART = '<path d="M4 19V5M4 19h16M8 15l4-4 3 3 5-6"></path>'


def write(name, html):
    """Writes a file under the repo root, only when its content changed."""
    path = os.path.join(ROOT, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    try:
        with open(path) as f:
            if f.read() == html:
                return
    except FileNotFoundError:
        pass
    with open(path, 'w') as f:
        f.write(html)


# ---------------------------------------------------------------- Home
home = head(title='ADASKET · Cardano index token, staking & project scoreboard', path='/', priority='1.0', extra=ld(ORG, {'@context': 'https://schema.org', '@type': 'WebSite', 'name': 'ADASKET', 'alternateName': 'The Cardano Market', 'url': SITE + '/', 'publisher': {'@id': SITE + '/#org'}}),
                   desc='Invest in Cardano projects and get things built: one token for the top working Cardano platforms with ADA staking built in, and a public scoreboard of the builders worth backing.') + header('/', dark=True) + f'''
<main id="main">
<section class="hero">
<div class="wrap">
<div class="hero-copy">
<span class="pill"><b>NEW</b>The first market for Cardano projects</span>
<p class="eyebrow">THE CARDANO MARKET</p>
<h1>Invest in Cardano projects. <span class="grad">Get things built.</span></h1>
<p class="lead">One token for Cardano's top working platforms, ADA staking built in, and a scoreboard of the builders worth backing. Crypto only. Your wallet. Your keys.</p>
<div class="actions">
<a class="btn btn-light" href="/top5.html">See the Top 5 Index</a>
<a class="btn btn-ghost-dark" href="/scoreboard.html">Open the Builder Scoreboard</a>
</div>
<div class="checks"><span>{CHECK} Non-custodial</span><span>{CHECK} No usernames or passwords</span><span>{CHECK} No deposits until the audit is published</span></div>
</div>
<div class="hero-card" aria-label="Example of the Top 5 Index">
<div class="card-head"><span class="t5">T5</span><span><b>Cardano Top 5 Index</b><br><span class="small">5 platforms + staked ADA</span></span><span class="tag">EXAMPLE</span></div>
<p class="big-number">₳ 1.1692</p>
<p class="small"><span style="color:#137A4B;font-weight:700">▲ 1.80%</span> past month · example value of 1 ADASKET5</p>
<svg viewBox="0 0 360 120" role="img" aria-label="Example chart of the Index against holding staked ADA" style="width:100%;height:120px;margin-top:10px">
<path d="M0 95 L30 92 L60 96 L90 84 L120 80 L150 83 L180 70 L210 72 L240 58 L270 62 L300 46 L330 50 L360 34 L360 120 L0 120 Z" fill="#E9F6EF"></path>
<path d="M0 95 L30 92 L60 96 L90 84 L120 80 L150 83 L180 70 L210 72 L240 58 L270 62 L300 46 L330 50 L360 34" fill="none" stroke="#137A4B" stroke-width="3" stroke-linejoin="round"></path>
<path d="M0 95 L60 93 L120 91 L180 89 L240 86 L300 84 L360 81" fill="none" stroke="#8592A8" stroke-width="2" stroke-dasharray="5 5"></path>
</svg>
<div class="bar" aria-hidden="true"><i style="flex:40;background:#004088"></i><i style="flex:15;background:#1464B8"></i><i style="flex:14;background:#3F86D6"></i><i style="flex:12;background:#6FA6E6"></i><i style="flex:10;background:#137A4B"></i><i style="flex:9;background:#5BB38A"></i></div>
<p class="small" style="margin-top:8px">Staked ADA 40% · 5 working platforms 60% · dashed line: just holding staked ADA</p>
</div>
</div>
</section>

<section class="block">
<div class="wrap">
<div class="grid grid-3">
<div class="stat" style="background:#EEF4FD"><p class="n" style="color:#1464B8">1 → 5</p><h3>One token, five platforms</h3><p>Own Cardano's top working DEX, lending, synthetics and derivatives platforms in one move.</p></div>
<div class="stat" style="background:#E9F6EF"><p class="n" style="color:#137A4B">5 days</p><h3>Staking rewards, built in</h3><p>The ADA in the Index is staked with independent pools and earns rewards every epoch.</p></div>
<div class="stat" style="background:#F3EEFB"><p class="n" style="color:#6B3FC0">0</p><h3>Passwords to steal</h3><p>No accounts, no emails, no personal data. Your wallet is the only way in.</p></div>
</div>
</div>
</section>

<section class="block soft">
<div class="wrap">
<p class="kicker">How it will work</p>
<h2>From wallet to working projects in three steps</h2>
<div class="grid grid-3">
<div class="card"><span class="step-n">1</span><h3 class="mt-16">Connect your wallet</h3><p>Lace, Eternl, VESPR or Typhon, with Ledger or Keystone through them. Sign one free message. No sign-up form. <a href="/learn/best-cardano-wallets.html">Compare Cardano wallets</a>.</p></div>
<div class="card"><span class="step-n">2</span><h3 class="mt-16">Deposit ADA, get ADASKET5</h3><p>Your ADA buys the basket in the right mix. ADASKET5 is your receipt: proof of your share of the vault.</p></div>
<div class="card"><span class="step-n">3</span><h3 class="mt-16">Earn, and leave any time</h3><p>Staking rewards every 5 days. Withdraw your share of every token whenever you want, with no one's permission.</p></div>
</div>
</div>
</section>

<section class="block">
<div class="wrap split">
<div class="main">
<p class="kicker">Builder Scoreboard · live data</p>
<h2>See who's actually building.</h2>
<p class="intro">Every Cardano project that has applied for community funding, ranked on what it builds and delivers. Price is never part of the score. Updated every night from public sources.</p>
<div data-scoreboard data-compact data-limit="5" data-start="early-mainnet">
<div class="table-wrap"><table><caption class="small" style="text-align:left;padding:12px 14px">Top projects already live on mainnet</caption>
<thead><tr><th class="num">#</th><th>Project</th><th>Builder Score</th><th class="num">Transactions, 30 days</th></tr></thead>
<tbody><tr><td colspan="4" class="muted">Loading live data…</td></tr></tbody></table></div>
<p class="small mt-16" data-meta></p>
</div>
<a class="btn btn-primary mt-24" href="/scoreboard.html">See all <span data-total></span> projects</a>
</div>
<div class="side">
<div class="card"><h3>How the score adds up</h3>
<div class="rows"><div><span>Build progress</span><span>35%</span></div><div><span>Traction (on-chain use)</span><span>25%</span></div><div><span>Delivery record</span><span>20%</span></div><div><span>Capital efficiency</span><span>10%</span></div><div><span>Transparency</span><span>10%</span></div></div>
<p class="small mt-16">Data, not advice. Nobody can pay to change a score. Wrong data about your project? <a href="https://github.com/Andrew1531/adasket/issues">Tell us on GitHub</a>.</p></div>
</div>
</div>
</section>

<section class="block soft">
<div class="wrap">
<p class="kicker">Built to be trusted</p>
<h2>Your crypto never leaves your control</h2>
<div class="grid grid-3">
<div class="card">{icon(I_SHIELD)}<h3 class="mt-16">Non-custodial</h3><p>Smart contracts hold the assets. The ADASKET team can never move your funds.</p></div>
<div class="card">{icon(I_EXIT)}<h3 class="mt-16">Guaranteed exit</h3><p>Withdrawals work even if our website or team goes offline, and even during a safety pause.</p></div>
<div class="card">{icon(I_CHART)}<h3 class="mt-16">Two price sources</h3><p>The vault only trades when the Orcfax oracle and a DEX price agree. If they don't, it pauses.</p></div>
<div class="card">{icon(I_KEY)}<h3 class="mt-16">Fee with a hard cap</h3><p>0.25% a year, free to deposit and withdraw. The contract refuses anything above 0.50%.</p></div>
<div class="card">{icon(I_WALLET)}<h3 class="mt-16">Changes wait 7 days</h3><p>New tokens, fee changes and new price sources wait 7 days in public, so you can leave first.</p></div>
<div class="card">{icon(I_CODE)}<h3 class="mt-16">Open source, audited first</h3><p>Code, rules and holdings are public. No mainnet deposits until an independent audit is published.</p></div>
</div>
<div class="flex mt-24"><a class="btn btn-ghost" href="/proof-of-vault.html">Preview the Proof of Vault page</a><a class="btn btn-ghost" href="https://github.com/Andrew1531/adasket/tree/main/contracts">Read the contracts</a></div>
</div>
</section>

<section class="block">
<div class="wrap">
<p class="kicker">Where we are</p>
<h2>Roadmap</h2>
<ol class="roadmap">
<li><p class="when">Done</p><h3>Whitepaper and rulebook</h3><p>The full design, open for feedback.</p></li>
<li class="now"><p class="when">Now</p><h3>Smart contracts</h3><p>Vault, receipt token, fee cap, price checks and safety pause written and tested.</p></li>
<li><p class="when">Next</p><h3>Public testnet</h3><p>Try it all with free testnet ADA. Testers get public credit.</p></li>
<li><p class="when">Then</p><h3>Independent audit</h3><p>Published in full before anything goes live.</p></li>
<li><p class="when">Then</p><h3>Guarded launch</h3><p>Mainnet with low deposit limits, raised in public steps.</p></li>
</ol>
</div>
</section>

<section class="block" style="padding-top:0">
<div class="wrap">
<div class="cta">
<div><h2>Back the builders. Own the Cardano market.</h2><p>Read the plan, follow the build, and join the testnet list.</p></div>
<div class="flex"><a class="btn btn-light" href="/whitepaper.html">Read the whitepaper</a><a class="btn btn-ghost-dark" href="https://x.com/adasket_">Follow @adasket_</a></div>
</div>
</div>
</section>
</main>
''' + FOOTER
write('index.html', home)

# ---------------------------------------------------------------- Top 5 Index
rules = [
    ('Live for 12+ months', 'The platform has run on Cardano mainnet for at least a year.'),
    ('Real usage', 'At least 1,000 transactions in the last 30 days, or $1M of value locked.'),
    ('Its own Cardano token', 'Not a stablecoin, a wrapped asset or a token with no platform behind it.'),
    ('The token has a use', 'It does something on the platform, beyond trading.'),
    ('Audited', 'A public security audit of its contracts.'),
    ('Actively developed', 'Code or releases in the last 90 days.'),
    ('Enough liquidity', 'At least ₳50,000 of DEX trading a day on average, and a ₳10,000 trade moves the price 2% or less.'),
    ('Insider transparency', 'Team and treasury wallets disclosed, with a public vesting schedule.'),
    ('No unlock cliff', 'Less than 5% of circulating supply unlocks in the next 90 days.'),
    ('Token traded 12+ months', 'A young token from an older platform waits.'),
    ('No conflict of interest', "No token tied to ADASKET's team or to the stake pool operators who approve its actions, ever."),
]
rule_cards = '\n'.join(f'<div class="card"><span class="badge b-blue">Rule {i}</span><h3 class="mt-16">{t}</h3><p>{b}</p></div>' for i, (t, b) in enumerate(rules, 1))
top5 = head(title='Cardano Top 5 Index: one token for Cardano DeFi · ADASKET', path='/top5.html', priority='0.9',
                   desc='One token for five working Cardano platforms plus staked ADA, chosen by a public rulebook.') + header('/top5.html') + f'''
<main id="main">
<section class="page-head"><div class="wrap">
<p class="kicker">Phase 1</p>
<h1>The Cardano Top 5 Index</h1>
<p class="intro">One token, ADASKET5, that holds five of Cardano's top working platforms plus staked ADA. Members are chosen by a public rulebook, not by us, and the vault is checked on-chain by anyone.</p>
</div></section>

<section class="block" style="padding-top:32px"><div class="wrap">
<div class="grid grid-3">
<div class="stat" style="background:#EEF4FD"><p class="n" style="color:#1464B8">40%</p><h3>Staked ADA</h3><p>The base of the vault, staked with independent pools for rewards every epoch.</p></div>
<div class="stat" style="background:#E9F6EF"><p class="n" style="color:#137A4B">60%</p><h3>Five platform tokens</h3><p>Each between 10% and 30% of this part, weighted by the square root of its size so no single project dominates.</p></div>
<div class="stat" style="background:#FFF9EC"><p class="n" style="color:#8A5A00">0.25%</p><h3>A year, capped at 0.50%</h3><p>Free to deposit and withdraw. The fee is taken as new shares to a public treasury address.</p></div>
</div>
</div></section>

<section class="block soft"><div class="wrap">
<p class="kicker">The rulebook</p>
<h2>Eleven rules every member must pass</h2>
<p class="intro">Missing data never counts as a pass. A newcomer must be 20% bigger than a current member to replace it, so the Index doesn't churn. These are draft thresholds from whitepaper v0.11, open for feedback and tuned on the testnet before launch.</p>
<div class="grid grid-3">
{rule_cards}
</div>
</div></section>

<section class="block"><div class="wrap">
<p class="kicker">Live candidate screen</p>
<h2>Who is being checked right now</h2>
<p class="intro">Our indexer screens Cardano platforms every night against the rules it can check from public data. The rest, such as audits and vesting, are checked by hand in public. This is a data screen, not a recommendation.</p>
<div data-candidates>
<div class="table-wrap"><table>
<thead><tr><th>Platform</th><th class="num">Transactions, 30 days</th><th class="num">Value locked</th><th class="num">Rules passed so far</th><th>Status</th></tr></thead>
<tbody><tr><td colspan="5" class="muted">Loading live data…</td></tr></tbody></table></div>
<p class="small mt-16" data-meta></p>
</div>
</div></section>

<section class="block soft"><div class="wrap split">
<div class="main">
<p class="kicker">Safety</p>
<h2>Built so bad prices can't hurt you</h2>
<div class="grid grid-2">
<div class="card"><h3>Two price sources</h3><p>Every token is priced by the Orcfax oracle and by a DEX pool. Both must be fresh (under an hour old) and within 2% of each other before the vault trades.</p></div>
<div class="card"><h3>Anyone can pause it</h3><p>If the two prices disagree, anyone can pause deposits and rebalancing for 24 hours. Withdrawals never pause.</p></div>
<div class="card"><h3>Limits on every trade</h3><p>A rebalance may lose at most 0.5% to trading costs, and no token may end up above its weight limit.</p></div>
<div class="card"><h3>Hard caps in the code</h3><p>No settings change can switch the protection off: the price gap can never be set above 10%, the fee never above 0.50%.</p></div>
</div>
</div>
<div class="side">
<div class="card"><h3>Your ways out</h3>
<div class="rows"><div><span>In kind</span><span>Always works</span></div><div><span>As ADA</span><span>When prices agree</span></div><div><span>Sell on a DEX</span><span>Instant, market price</span></div></div>
<p class="small mt-16">Withdrawing in kind gives you your exact share of every token, shown before you sign.</p></div>
<div class="card"><h3>Read the details</h3><p>Section 5 of the whitepaper has the full rulebook, the weighting formula and the safety rules.</p><a class="btn btn-ghost btn-sm mt-16" href="/whitepaper.html">Open the whitepaper</a></div>
</div>
</div></section>
</main>
''' + FOOTER
write('top5.html', top5)

# ---------------------------------------------------------------- Scoreboard
def _board_rows():
    live = sorted([p for p in SB['projects'] if p['stage'] == 'Early Mainnet'], key=lambda p: p.get('rankInStage') or 9999)[:25]
    out = []
    for p in live:
        m = p.get('metrics') or {}
        t = p['funding']['totals']
        sc = p['builderScore']['score']
        tx = m.get('txCount30d')
        tv = m.get('tvlUsd')
        out.append('<tr><td class="num">%s</td><td><a href="/projects/%s.html">%s</a></td><td>%s</td><td class="num">%s</td><td class="num">%s</td><td class="num">%s of %s</td></tr>' % (
            p.get('rankInStage', ''), p['id'], _html.escape(p['name']), sc if sc is not None else '–',
            f'{tx:,}' if isinstance(tx, int) else '–', f'${tv:,.0f}' if tv else '–', t['funded'], t['applied']))
    return '\n'.join(out)


BOARD_ROWS = _board_rows()

board = head(title='Cardano projects ranked: Builder Scoreboard · ADASKET', path='/scoreboard.html', priority='0.9',
                    desc='Every Cardano project that applied for community funding, ranked on what it builds and delivers. Price is never part of the score.') + header('/scoreboard.html') + '''
<main id="main">
<section class="page-head"><div class="wrap">
<p class="kicker">Live data · updated nightly</p>
<h1>Builder Scoreboard</h1>
<p class="intro">Every Cardano project that has publicly applied for community funding, such as a Project Catalyst proposal, ranked within its stage on what it builds and delivers. Price is never part of the score.</p>
</div></section>
<section class="block" style="padding-top:24px"><div class="wrap split">
<div class="main" data-scoreboard data-limit="25" data-start="early-mainnet">
<div class="tabs" role="tablist" aria-label="Stage">
<button type="button" role="tab" data-stage="early-mainnet" aria-selected="true">Early Mainnet</button>
<button type="button" role="tab" data-stage="testnet" aria-selected="false">Testnet</button>
<button type="button" role="tab" data-stage="idea" aria-selected="false">Idea</button>
</div>
<div class="table-wrap"><table>
<thead><tr><th class="num">Rank</th><th>Project</th><th>Builder Score</th><th class="num">Transactions, 30 days</th><th class="num">Value locked</th><th class="num">Proposals funded</th></tr></thead>
<tbody>''' + BOARD_ROWS + '''</tbody></table></div>
<p class="small mt-16" data-meta></p>
<p class="mt-16"><a class="btn btn-ghost btn-sm" href="/projects/">Browse all Cardano projects</a> <a class="btn btn-ghost btn-sm" href="/learn/cardano-projects-ranked.html">How the score works</a></p>
<p class="small">The full data for all <span data-total></span> projects is open on <a href="https://github.com/Andrew1531/adasket/tree/main/data">GitHub</a>.</p>
</div>
<div class="side">
<div class="card"><h3>How the score works</h3>
<div class="rows"><div><span>Build progress</span><span>35%</span></div><div><span>Traction (on-chain use)</span><span>25%</span></div><div><span>Delivery record</span><span>20%</span></div><div><span>Capital efficiency</span><span>10%</span></div><div><span>Transparency</span><span>10%</span></div></div>
<p class="small mt-16">Scores are drafts. Capital efficiency and penalties need a manual review and aren't counted yet, so each score is worked out from the parts that have public data. Planned penalties: −10 for each missed milestone, −10 for 30+ days without a public update, −25 for an unresolved security incident, −25 for team tokens sold outside the vesting schedule.</p></div>
<div class="card"><h3>Is your project's data wrong?</h3><p>Missing, merged with another project, in the wrong stage or showing wrong numbers? Tell us and we fix the data in public. Scores are never changed for payment.</p><a class="btn btn-ghost btn-sm mt-16" href="https://github.com/Andrew1531/adasket/issues">Report it on GitHub</a></div>
<div class="callout"><strong>Data, not advice.</strong> Stages and scores are automatic drafts until reviewed. A high score is not a reason to buy anything.</div>
</div>
</div></section>
</main>
''' + FOOTER
write('scoreboard.html', board)

# ---------------------------------------------------------------- Proof of Vault
holdings = [('ADA', 'Staked with independent pools', '467,680', '467,680', '40.0%', '#004088'),
            ('Project 1', 'DEX', '208,786', '175,380', '15.0%', '#1464B8'),
            ('Project 2', 'Lending', '528,026', '163,688', '14.0%', '#3F86D6'),
            ('Project 3', 'Synthetics', '73,075', '140,304', '12.0%', '#6FA6E6'),
            ('Project 4', 'Derivatives', '2,338,400', '116,920', '10.0%', '#137A4B'),
            ('Project 5', 'DEX aggregator', '876,900', '105,228', '9.0%', '#5BB38A')]
hrows = '\n'.join(f'<tr><td><span class="flex" style="gap:10px"><i style="width:10px;height:10px;border-radius:3px;background:{c}"></i><span><b>{n}</b><br><span class="small">{s}</span></span></span></td><td class="num">{a}</td><td class="num">₳ {v}</td><td class="num">{w}</td><td><span class="badge b-green">{"—" if n == "ADA" else "2 agree"}</span></td></tr>' for n, s, a, v, w, c in holdings)
pov = head(title='Proof of Vault · ADASKET', path='/proof-of-vault.html', priority='0.6',
                  desc='Everything in the ADASKET vault, read straight from the Cardano blockchain: holdings, fees, who signs and approves, and pending changes.') + header('/proof-of-vault.html') + f'''
<main id="main">
<section class="page-head"><div class="wrap">
<p class="kicker">Proof of Vault · preview</p>
<h1>Everything in the vault, checked on-chain</h1>
<p class="intro">When the vault launches, this page reads it straight from the Cardano blockchain: what it holds, the fee collected, who can approve changes and what is waiting to change. You won't have to take our word for anything.</p>
<div class="callout mt-24"><strong>This is a preview with example numbers.</strong> It goes live with the public testnet, reading the real test vault.</div>
</div></section>

<section class="block" style="padding-top:24px"><div class="wrap">
<div class="callout" style="display:flex;flex-wrap:wrap;gap:24px;align-items:center">
<div style="flex:999 1 420px">
<p class="small" style="font-weight:700;color:#8A5A00">EXAMPLE · PENDING CHANGE · WAITING OUT THE 7-DAY DELAY</p>
<h2 style="font-size:24px;margin-top:6px">Add Project 6 to the approved-token list</h2>
<p class="mt-16">Signed by ADASKET and approved by 2 of 3 stake pool operators. Until it takes effect nothing changes. If you don't agree, you can withdraw your full share before then.</p>
<div class="flex mt-16"><span class="btn btn-primary btn-sm" aria-disabled="true">Withdraw before this applies</span><span class="small">(works once the vault is live)</span></div>
</div>
<div class="card" style="flex:1 1 260px;border-color:#F2D9A6">
<p class="small" style="font-weight:600;color:#6B4A00">Takes effect in</p>
<div class="countdown" data-countdown data-ms="483761000"><div><b>5</b><span>days</span></div><div><b>14</b><span>hours</span></div><div><b>22</b><span>min</span></div><div><b>41</b><span>sec</span></div></div>
<p class="small mt-16">The contract refuses it any earlier.</p>
</div>
</div>

<div class="split mt-24">
<div class="main">
<div class="card">
<h2 style="font-size:24px">What the vault holds</h2>
<div class="grid grid-3" style="margin-top:16px">
<div class="stat" style="background:#F3F6FB;padding:16px"><p class="small">Total value</p><p style="font-family:Outfit;font-weight:700;font-size:22px">₳ 1,169,200</p></div>
<div class="stat" style="background:#F3F6FB;padding:16px"><p class="small">ADASKET5 in circulation</p><p style="font-family:Outfit;font-weight:700;font-size:22px">1,000,000</p></div>
<div class="stat" style="background:#F3F6FB;padding:16px"><p class="small">Value of 1 ADASKET5</p><p style="font-family:Outfit;font-weight:700;font-size:22px">₳ 1.1692</p></div>
</div>
<div class="table-wrap"><table>
<thead><tr><th>Token</th><th class="num">Amount held</th><th class="num">Value</th><th class="num">Share</th><th>Prices</th></tr></thead>
<tbody>
{hrows}
</tbody></table></div>
<p class="small mt-16">The vault can only hold ADA and tokens on its approved-token list. Every amount comes from the vault's own on-chain record, the same one the smart contract checks.</p>
</div>
</div>
<div class="side">
<div class="card"><h3>Service fee</h3>
<div class="rows"><div><span>Rate</span><span>0.25% a year</span></div><div><span>Hard cap in the contract</span><span>0.50% a year</span></div><div><span>Collected to date</span><span>1,284.6 ADASKET5</span></div><div><span>Treasury address</span><span class="mono">addr1q9…7twx</span></div></div>
<p class="small mt-16">The fee is paid as new ADASKET5 to a public address. No token ever leaves the vault for it.</p></div>
<div class="card"><h3>Who signs</h3>
<div class="rows"><div><span>ADASKET (only signer)</span><span class="mono">key a1f3…9c20</span></div></div>
<h3 class="mt-24">Who approves <span class="badge b-blue">2 of 3</span></h3>
<div class="rows"><div><span>Stake pool [POOL 1]</span><span class="mono">key 7be0…41d8</span></div><div><span>Stake pool [POOL 2]</span><span class="mono">key c45a…e7b3</span></div><div><span>Stake pool [POOL 3]</span><span class="mono">key 3d92…b0a6</span></div></div>
<p class="small mt-16">ADASKET signs every action. Proposals, rebalancing, ending a pause and key changes also need 2 of 3 independent stake pool operators to approve. Approvers can't act on their own, and the vault never stakes with an approver's pool.</p></div>
</div>
</div>

<div class="panel-dark mt-24">
<h2 style="font-size:26px">What no signature can do</h2>
<p class="mt-16">These are rules in the smart contract, not promises. Not even ADASKET and every approver together can break them.</p>
<div class="grid grid-3">
<div class="card"><h3>Take your share</h3><p>Nothing leaves the vault unless matching ADASKET5 is burned by its owner.</p></div>
<div class="card"><h3>Block a withdrawal</h3><p>Withdrawing in kind never needs a signature, even during a pause.</p></div>
<div class="card"><h3>Raise the fee past 0.50%</h3><p>The cap is written into the contract. Any change within it waits 7 days.</p></div>
<div class="card"><h3>Skip the 7-day wait</h3><p>New tokens, fee changes and new price sources all wait 7 days, in public.</p></div>
</div>
</div>
</div></section>
</main>
''' + FOOTER
write('proof-of-vault.html', pov)

# ---------------------------------------------------------------- Testnet
testnet = head(title='ADASKET public testnet on Cardano Preview', path='/testnet.html', priority='0.7',
                      desc='Try ADASKET with free testnet ADA on the Cardano Preview network. Join the list to hear when it opens.') + header('/testnet.html') + '''
<main id="main">
<section class="page-head"><div class="wrap">
<p class="kicker">Public testnet · Preview network · coming soon</p>
<h1>Try ADASKET with free testnet ADA</h1>
<p class="intro">Before anything goes live, everyone can try the whole platform on Cardano's Preview test network: deposit, withdraw, and watch a safety pause happen. Testnet ADA has no value, so nobody can lose anything. Find a real bug and you get public credit.</p>
</div></section>

<section class="block" style="padding-top:24px"><div class="wrap split">
<div class="main">
<div class="card" id="join"><h2 style="font-size:26px">Join the testnet list</h2>
<p class="mt-16">No account and no wallet needed. Follow us on X, or send us an email, and we'll tell you the day the testnet opens.</p>
<div class="flex mt-24"><a class="btn btn-primary" href="https://x.com/adasket_">Follow @adasket_ on X</a><a class="btn btn-ghost" href="mailto:hello@adasket.net?subject=Testnet%20list">Email hello@adasket.net</a></div>
<p class="small mt-16">We will never ask for your recovery phrase or for funds. Anyone who does is a scammer.</p></div>

<div class="card mt-24"><h2 style="font-size:24px">What you'll be able to try</h2>
<div class="grid grid-2">
<div><h3 style="font-size:17px">Make a deposit</h3><p class="small">Deposit testnet ADA and get test ADASKET5 back.</p></div>
<div><h3 style="font-size:17px">Withdraw in kind</h3><p class="small">Get your exact share of every test token, shown before you sign.</p></div>
<div><h3 style="font-size:17px">Watch a safety pause</h3><p class="small">Deposits wait, withdrawals keep working.</p></div>
<div><h3 style="font-size:17px">Follow a proposal</h3><p class="small">See a change wait out its 7 days on the Proof of Vault page.</p></div>
</div></div>

<div class="card mt-24"><h2 style="font-size:24px">The test basket</h2>
<p class="mt-16">The real platform tokens only exist on Cardano's main network, so the test vault holds stand-in test tokens with no value, marked with a "t". For example:</p>
<div class="table-wrap"><table><thead><tr><th>Test token</th><th>Stands in for</th><th>Type</th></tr></thead><tbody>
<tr><td><b>tMIN</b></td><td>Minswap</td><td>DEX</td></tr>
<tr><td><b>tINDY</b></td><td>Indigo</td><td>Synthetics</td></tr>
<tr><td><b>tLQ</b></td><td>Liqwid</td><td>Lending</td></tr>
<tr><td><b>tSURF</b></td><td>Surf Lending</td><td>Lending</td></tr>
<tr><td><b>tWRT</b></td><td>WingRiders</td><td>DEX</td></tr>
</tbody></table></div>
<p class="small mt-16">Examples only: the real Index members are chosen later by the rulebook.</p></div>
</div>
<div class="side">
<div class="card"><h3>Get ready in 3 steps</h3>
<ol class="steps"><li>Install Lace or Eternl.</li><li>Switch the network to <b>Preview</b>.</li><li>Get free testnet ADA from the <a href="https://docs.cardano.org/cardano-testnets/tools/faucet">Cardano faucet</a>.</li></ol></div>
<div class="panel-dark"><h3 style="font-family:Outfit;font-size:20px">Bug bounty</h3><p class="mt-16">Opens after the independent audit is published, paid in ADA from the ADASKET treasury. Testnet reports earn public credit before then.</p></div>
<div class="faq">
<details><summary>Can I lose anything on the testnet?</summary><p>No. Testnet ADA and the test tokens have no value.</p></details>
<details><summary>When does it open?</summary><p>When the contracts, the app and the batcher are ready on Preview. Join the list to hear first.</p></details>
<details><summary>Do I need to give personal details?</summary><p>No. There are no accounts. Your wallet is your login.</p></details>
</div>
</div>
</div></section>
</main>
''' + FOOTER
write('testnet.html', testnet)


# ---------------------------------------------------------------- Legal pages
UPDATED = 'December 11, 2026'


def legal_page(fname, title, desc, kicker, h1, intro, body):
    html = head(title=title, path='/' + fname, desc=desc, priority='0.2') + header('/' + fname) + f"""
<main id="main">
<section class="page-head"><div class="wrap">
<p class="kicker">{kicker}</p>
<h1>{h1}</h1>
<p class="intro">{intro}</p>
<p class="small mt-16">Last updated: {UPDATED}</p>
</div></section>
<section class="block" style="padding-top:24px"><div class="wrap"><article class="legal">
{body}
</article></div></section>
</main>
""" + FOOTER
    write(fname, html)


legal_page('privacy.html', 'Privacy Policy · ADASKET',
           'What adasket.net collects, why, and how to opt out. No accounts, no passwords, only connected wallets.',
           'Privacy Policy', 'Your privacy, in plain words',
           'ADASKET has no accounts and no passwords, and it never will. This page explains the little that this website does collect, and how to turn it off.',
           """
<div class="card summary"><h2>The short version</h2><ul>
<li>We never ask for your name, password or recovery phrase. Your wallet is your login.</li>
<li>This website counts visits with Google Analytics. You can block it at any time.</li>
<li>We never sell data, and we never see your wallet or your funds through this website.</li>
<li>If you email us, we keep your email only to reply.</li>
</ul></div>

<h2>1. Who we are</h2>
<p>adasket.net is run by LAD MEDIA (<a href="https://ladmedia.co">ladmedia.co</a>). ADASKET is a project of LAD MEDIA. Contact: <a href="mailto:hello@adasket.net">hello@adasket.net</a>.</p>

<h2>2. What we collect</h2>
<h3>Visit statistics (Google Analytics)</h3>
<p>We use Google Tag Manager and Google Analytics 4 to understand how many people visit and which pages they read. Google Analytics sets cookies (named <code>_ga</code>) and collects things like the pages you view, how you arrived (for example from X or a search), your device and browser type, and your approximate region. Google Analytics 4 does not store full IP addresses. We use these numbers only as totals to decide what to build next.</p>
<h3>Emails you send us</h3>
<p>If you write to hello@adasket.net, for example to join the testnet list, we keep your email address and message so we can reply and tell you when the testnet opens. Ask us at any time and we will delete them.</p>
<h3>What we never collect</h3>
<ul>
<li>No user names or passwords. There are no accounts.</li>
<li>No recovery phrases or private keys. Anyone asking for them is not ADASKET.</li>
<li>No bank details. ADASKET works only with ADA and Cardano tokens.</li>
</ul>

<h2>3. Services that host and serve this website</h2>
<p>The website is hosted on GitHub Pages and served through Cloudflare, and its fonts come from Google Fonts. Like any web host, these services see your IP address when your browser loads a page, and may keep short security logs under their own privacy policies:
<a href="https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement">GitHub</a>,
<a href="https://www.cloudflare.com/privacypolicy/">Cloudflare</a>,
<a href="https://policies.google.com/privacy">Google</a>.</p>

<h2>4. When the platform launches</h2>
<p>The ADASKET app will connect to your Cardano wallet only when you choose to connect it. It reads your public wallet address and balances to show your holdings. Everything on the Cardano blockchain, including addresses and transactions, is public by design and cannot be deleted by anyone. ADASKET never holds your keys and cannot move your funds. We will update this page before the app goes live.</p>

<h2>5. How to opt out</h2>
<ul>
<li>Install Google's <a href="https://tools.google.com/dlpage/gaoptout">Analytics opt-out browser add-on</a>.</li>
<li>Block cookies or use a tracker blocker in your browser. The site works the same without them.</li>
</ul>

<h2>6. Your choices</h2>
<p>You can ask us what we hold about you (usually nothing, or only your emails), ask us to correct it, or ask us to delete it. Email <a href="mailto:hello@adasket.net">hello@adasket.net</a> and we will answer within 30 days.</p>

<h2>7. Children</h2>
<p>ADASKET is not meant for anyone under 18, and we do not knowingly collect anything from them.</p>

<h2>8. Changes</h2>
<p>If this policy changes, we will update this page and the date at the top. Bigger changes will also be posted on <a href="https://x.com/adasket_">X @adasket_</a>.</p>
""")

legal_page('terms.html', 'Terms of Use · ADASKET',
           'The terms for using adasket.net while ADASKET is in development.',
           'Terms of Use', 'Terms of Use',
           'These terms cover this website while ADASKET is in development. By using adasket.net you agree to them. Full platform terms will be published, after a legal review, before anything goes live on mainnet.',
           """
<div class="card summary"><h2>The short version</h2><ul>
<li>ADASKET is in development. Nothing is live and no deposits are accepted.</li>
<li>Nothing on this website is financial advice or an offer to sell anything.</li>
<li>Crypto assets are volatile and can lose most or all of their value.</li>
<li>Only use official links. We will never ask for your recovery phrase or for funds.</li>
</ul></div>

<h2>1. Who runs this website</h2>
<p>adasket.net is run by LAD MEDIA (<a href="https://ladmedia.co">ladmedia.co</a>). ADASKET is a project of LAD MEDIA. "We" and "us" on this page mean LAD MEDIA and the ADASKET project.</p>

<h2>2. In development</h2>
<p>ADASKET is not live. There is no wallet to connect, no deposits are accepted, and the ADASKET5 token does not exist on mainnet yet. Screens, numbers, fees, rules and dates shown on this website are plans and examples, and may change before launch. Anyone asking you to connect a wallet or send ADA or tokens "to ADASKET" today is not us.</p>

<h2>3. Not advice, not an offer</h2>
<p>Everything here is general information about a project in development. It is not financial, investment, tax or legal advice, and it is not an offer or a request to buy or sell any token or asset. Decide for yourself, and get your own advice if you need it.</p>

<h2>4. Data on this website</h2>
<p>The Builder Scoreboard, the Top 5 candidate screen and similar pages are drafts made automatically from public sources such as Project Catalyst, DefiLlama and on-chain data. They can be incomplete, out of date or wrong. A score or a rank is data, not a recommendation, and does not mean a project is endorsed by us.</p>

<h2>5. Risks of crypto and smart contracts</h2>
<p>When the platform launches, using it will carry real risks, including: prices of ADA and Cardano tokens falling sharply; bugs in smart contracts, even after an audit; failures of price feeds, exchanges or wallets; network congestion; and changes in the rules of the country you live in. Only use what you can afford to lose. On the public testnet, testnet ADA and test tokens have no value.</p>

<h2>6. Your wallet, your keys</h2>
<p>ADASKET is designed to be non-custodial: you keep control of your wallet, and only you can sign your transactions. You are responsible for your wallet, your recovery phrase and every transaction you sign. Transactions on Cardano are final and cannot be reversed by us.</p>

<h2>7. Acceptable use</h2>
<p>Please don't use this website to break the law, attack or overload it, or pretend to be ADASKET or LAD MEDIA. Our only official channels are adasket.net, <a href="https://x.com/adasket_">X @adasket_</a>, <a href="https://github.com/Andrew1531/adasket">github.com/Andrew1531/adasket</a> and hello@adasket.net.</p>

<h2>8. Code, names and content</h2>
<p>ADASKET's code is open source under the Apache License 2.0 (see the <a href="https://github.com/Andrew1531/adasket">GitHub repository</a>). That license covers the code, not the names. The names ADASKET and LAD MEDIA, the logos and the design of this website belong to LAD MEDIA, and you may not use them in a way that suggests you are us or that we endorse you. Platform names and tokens mentioned on this website belong to their own teams.</p>

<h2>9. Links to other sites</h2>
<p>We link to other websites, such as Cardano wallets, block explorers and project sites. We don't control them and aren't responsible for them.</p>

<h2>10. No warranty, limited liability</h2>
<p>This website and everything on it are provided "as is", without any warranty. To the fullest extent the law allows, LAD MEDIA is not liable for any loss that comes from using this website or relying on what it says.</p>

<h2>11. Changes</h2>
<p>We may update these terms as ADASKET develops. The date at the top shows the latest version. Bigger changes will also be posted on <a href="https://x.com/adasket_">X @adasket_</a>.</p>

<h2>12. Contact</h2>
<p>Questions: <a href="mailto:hello@adasket.net">hello@adasket.net</a>.</p>
""")


# ================================================================ Search pages
# Project directory, project pages, category pages, Learn guides, sitemap,
# robots.txt and the 404 page. All built from data/scoreboard.json, which the
# nightly indexer refreshes.

def esc(v):
    return _html.escape(str(v), quote=True)


def num(v):
    return f'{v:,.0f}' if isinstance(v, (int, float)) else '–'


def usd(v):
    if not isinstance(v, (int, float)) or v <= 0:
        return '–'
    if v >= 1_000_000:
        return f'${v / 1_000_000:.1f}M'
    if v >= 1_000:
        return f'${v / 1_000:.0f}K'
    return f'${v:,.0f}'


def slug(text):
    return re.sub(r'[^a-z0-9]+', '-', text.lower()).strip('-')


def plural(n, one, many=None):
    return f'{n:,} {one if n == 1 else (many or one + "s")}'


STAGE_SLUG = {'Early Mainnet': 'early-mainnet', 'Testnet': 'testnet', 'Idea': 'idea'}
STAGE_BADGE = {'Early Mainnet': 'b-green', 'Testnet': 'b-blue', 'Idea': 'b-amber'}
PART_NAMES = [('build', 'Build progress', 35), ('traction', 'Traction (real users)', 25),
              ('delivery', 'Delivery record', 20), ('capital', 'Capital efficiency', 10),
              ('transparency', 'Transparency', 10)]

UPDATED = SB.get('generatedAt', '')[:10]


def listed(p):
    """In the directory: live or testnet projects, and any idea that was funded."""
    return p['stage'] != 'Idea' or p['funding']['totals']['funded'] > 0


def has_page(p):
    """Its own page only when there is enough real information to be useful."""
    links = p.get('links') or {}
    return (p['stage'] == 'Early Mainnet' or bool(p.get('description'))
            or any(links.get(k) for k in ('website', 'github', 'twitter'))
            or len(p['funding']['recentProposals']) >= 2 or p['funding']['totals']['applied'] >= 3)


LISTED = sorted([p for p in SB['projects'] if listed(p)],
                key=lambda p: (-(p['builderScore']['score'] or 0), p['name'].lower()))
PAGED = {p['id'] for p in LISTED if has_page(p)}
CATS = {}
for p in LISTED:
    if p['category'] != 'Other':
        CATS.setdefault(p['category'], []).append(p)


def purl(p):
    return f"/projects/{p['id']}.html"


def plink(p):
    if p['id'] in PAGED:
        return f'<a href="{purl(p)}">{esc(p["name"])}</a>'
    props = p['funding']['recentProposals']
    if props and props[0].get('link'):
        return f'<a href="{esc(props[0]["link"])}" rel="nofollow noopener">{esc(p["name"])}</a>'
    return esc(p['name'])


def score_badge(p):
    s = p['builderScore']['score']
    return f'<strong>{s}</strong><span class="muted">/100</span>' if s is not None else '<span class="muted">–</span>'


def rows_table(projects, rank=True):
    out = ['<div class="table-wrap"><table><thead><tr>' + ('<th class="num">#</th>' if rank else '') +
           '<th>Project</th><th>Category</th><th>Stage</th><th>Builder Score</th><th class="num">Transactions, 30 days</th>'
           '<th class="num">Value locked</th><th class="num">Proposals funded</th></tr></thead><tbody>']
    for i, p in enumerate(projects, 1):
        m = p.get('metrics') or {}
        t = p['funding']['totals']
        out.append('<tr>' + (f'<td class="num">{i}</td>' if rank else '') +
                   f'<td>{plink(p)}</td><td>{esc(p["category"])}</td>'
                   f'<td><span class="badge {STAGE_BADGE[p["stage"]]}">{esc(p["stage"])}</span></td>'
                   f'<td>{score_badge(p)}</td><td class="num">{num(m.get("txCount30d"))}</td>'
                   f'<td class="num">{usd(m.get("tvlUsd"))}</td><td class="num">{t["funded"]} of {t["applied"]}</td></tr>')
    out.append('</tbody></table></div>')
    return '\n'.join(out)


DISCLAIMER = (f'<div class="callout mt-24"><strong>Data, not advice.</strong> Collected automatically from public sources '
              f'(Project Catalyst records, DefiLlama and on-chain data) and updated nightly; last update {UPDATED}. Stages and '
              'scores are drafts until reviewed, and a high score is not a reason to buy anything. Something wrong? '
              'Email <a href="mailto:hello@adasket.net">hello@adasket.net</a> or '
              '<a href="https://github.com/Andrew1531/adasket/issues">report it on GitHub</a>.</div>')


def page_head(kicker, h1, intro):
    return (f'<section class="page-head"><div class="wrap"><p class="kicker">{kicker}</p>'
            f'<h1>{h1}</h1><p class="intro">{intro}</p></div></section>')


# ---------------------------------------------------------------- One page per project
def project_page(p):
    t = p['funding']['totals']
    m = p.get('metrics') or {}
    bs = p['builderScore']
    links = p.get('links') or {}
    cat = p['category']
    cat_txt = 'Cardano project' if cat == 'Other' else f'Cardano {cat.lower()} project'
    funded_txt = (f'It has applied to Project Catalyst, Cardano\'s community fund, {plural(t["applied"], "time")}: '
                  f'{t["funded"]} funded and {t["completed"]} completed.')
    lead = esc(p['description']) if p.get('description') else f'{esc(p["name"])} is a {cat_txt}.'
    desc_meta = (p['description'] or f'{p["name"]} is a {cat_txt}.') + ' ' + \
        (f'Builder Score {bs["score"]}/100, stage: {p["stage"]}. ' if bs['score'] is not None else f'Stage: {p["stage"]}. ') + \
        f'{t["funded"]} of {t["applied"]} Catalyst proposals funded.'
    if len(desc_meta) > 300:
        desc_meta = desc_meta[:297].rsplit(' ', 1)[0] + '…'
    title = f'{p["name"]}: {cat_txt[0].upper() + cat_txt[1:]}' + \
        (f', Builder Score {bs["score"]}' if bs['score'] is not None else '') + ' · ADASKET'

    parts = ''.join(
        f'<div><span>{name} ({w}%)</span><span>{bs["parts"].get(k) if bs["parts"].get(k) is not None else "not scored yet"}</span></div>'
        for k, name, w in PART_NAMES)
    notes = ''.join(f'<li>{esc(n)}</li>' for n in (bs.get('notes') or []))
    act = []
    if m.get('txCount30d') is not None:
        act.append(f'<div><span>Transactions, last 30 days</span><span>{num(m["txCount30d"])}</span></div>')
    if m.get('tvlUsd'):
        act.append(f'<div><span>Value locked</span><span>{usd(m["tvlUsd"])}</span></div>')
    act_html = ('<div class="rows">' + ''.join(act) + '</div>') if act else \
        '<p>No public on-chain usage found yet. Once the project is live and used on Cardano mainnet, its activity shows here.</p>'
    props = ''.join(
        f'<li><a href="{esc(x["link"])}" rel="nofollow noopener">{esc(x["title"])}</a> · {esc(x.get("fund") or "")} · '
        f'{esc((x.get("status") or "").replace("_", " "))}'
        + (f' · {num(x["requested"])} {esc(x.get("currency") or "")} requested' if x.get('requested') else '') + '</li>'
        for x in p['funding']['recentProposals'] if x.get('link'))
    money = []
    if t.get('requestedAda'):
        money.append(f'<div><span>Requested in ADA</span><span>₳{num(t["requestedAda"])}</span></div>')
    if t.get('requestedUsd'):
        money.append(f'<div><span>Requested in USD</span><span>${num(t["requestedUsd"])}</span></div>')
    ext = [(links.get('website'), 'Website'), (links.get('github'), 'GitHub'), (links.get('twitter'), 'X / Twitter')]
    ext_html = ' · '.join(f'<a href="{esc(u)}" rel="noopener">{n}</a>' for u, n in ext if u)
    related = [q for q in (CATS.get(cat) or [x for x in LISTED if x['stage'] == p['stage']])
               if q['id'] != p['id'] and q['id'] in PAGED][:8]
    rel_html = ''.join(f'<li>{plink(q)} <span class="muted">· {score_badge(q)}</span></li>' for q in related)
    cat_link = f'<a href="/projects/category/{slug(cat)}.html">{esc(cat)}</a>' if cat in CATS else esc(cat)
    about = {'@type': 'Thing', 'name': p['name']}
    if p.get('description'):
        about['description'] = p['description']
    same = [u for u, _ in ext if u]
    if same:
        about['url'] = same[0]
        about['sameAs'] = same
    data = ld(crumbs(('Home', '/'), ('Cardano projects', '/projects/'), (p['name'], purl(p))),
              {'@context': 'https://schema.org', '@type': 'WebPage', 'name': title, 'url': SITE + purl(p),
               'description': desc_meta, 'dateModified': UPDATED, 'about': about,
               'publisher': {'@type': 'Organization', 'name': 'ADASKET', 'url': SITE + '/'}})
    body = f'''
<main id="main">
<section class="page-head"><div class="wrap">
<p class="small"><a href="/projects/">Cardano projects</a> › {cat_link}</p>
<p class="kicker mt-16">{esc(cat_txt)}</p>
<h1>{esc(p["name"])}</h1>
<p class="intro">{lead} {funded_txt}</p>
<p class="mt-16"><span class="badge {STAGE_BADGE[p["stage"]]}">{esc(p["stage"])}</span> <span class="small">{esc(p.get("stageReason") or "")}</span></p>
{f'<p class="mt-16">{ext_html}</p>' if ext_html else ''}
</div></section>
<section class="block" style="padding-top:24px"><div class="wrap split">
<div class="main">
<div class="card"><h2 style="font-size:22px">Builder Score: {bs["score"] if bs["score"] is not None else "not scored yet"}{"/100" if bs["score"] is not None else ""}</h2>
<p class="small">Ranked #{p.get("rankInStage", "–")} of the {esc(p["stage"])} projects. {"Provisional: " if bs.get("provisional") else ""}based on {bs.get("coverage", 0)}% of the data the score uses.</p>
<div class="rows">{parts}</div>
{f'<ul class="small mt-16 list">{notes}</ul>' if notes else ''}
<p class="small mt-16"><a href="/learn/cardano-projects-ranked.html">How the Builder Score works</a></p></div>
<div class="card mt-24"><h2 style="font-size:22px">On-chain activity</h2>{act_html}</div>
<div class="card mt-24"><h2 style="font-size:22px">Project Catalyst funding</h2>
<div class="rows"><div><span>Proposals submitted</span><span>{t["applied"]}</span></div><div><span>Funded</span><span>{t["funded"]}</span></div><div><span>Completed</span><span>{t["completed"]}</span></div>{"".join(money)}</div>
{f'<h3 class="mt-24" style="font-size:17px">Recent proposals</h3><ul class="list mt-16">{props}</ul>' if props else ''}
</div>
{DISCLAIMER}
</div>
<div class="side">
{f'<div class="card"><h3>More {esc(cat.lower()) if cat != "Other" else "Cardano"} projects</h3><ul class="list mt-16">{rel_html}</ul><p class="small mt-16">{cat_link if cat in CATS else "<a href=/projects/>All Cardano projects</a>"}</p></div>' if rel_html else ''}
<div class="card mt-24"><h3>What is ADASKET?</h3><p>A Cardano index token for the top working platforms, with staked ADA built in, and this public scoreboard of the builders worth backing. In development.</p><a class="btn btn-ghost btn-sm mt-16" href="/">See how it works</a></div>
</div>
</div></section>
</main>
'''
    write('projects/' + p['id'] + '.html',
          head(title, purl(p), desc_meta, extra=data, priority='0.5' if p['stage'] != 'Idea' else '0.4')
          + header('/scoreboard.html') + body + FOOTER)


for _p in LISTED:
    if _p['id'] in PAGED:
        project_page(_p)

# remove pages of projects that no longer qualify
_pdir = os.path.join(ROOT, 'projects')
for _f in os.listdir(_pdir):
    if _f.endswith('.html') and _f != 'index.html' and _f[:-5] not in PAGED:
        os.remove(os.path.join(_pdir, _f))


# ---------------------------------------------------------------- Category pages
CAT_INTRO = {
    'DEX': 'decentralized exchanges (DEXs), where you swap Cardano native tokens straight from your wallet',
    'Lending': 'lending and borrowing protocols, where you can lend ADA and tokens or borrow against them',
    'DeFi': 'decentralized finance (DeFi) protocols',
    'Wallet': 'wallets for holding ADA and Cardano native tokens and signing transactions',
    'NFT': 'NFT marketplaces, tools and collections',
    'Gaming': 'blockchain games and gaming platforms',
    'Infrastructure': 'infrastructure and developer tools: SDKs, indexers, APIs and node software',
    'Identity': 'digital identity and credential projects',
    'Governance': 'governance tools for Cardano\'s on-chain voting, DReps and treasury',
    'Bridge & Layer 2': 'bridges and layer-2 networks that connect or scale Cardano',
    'Analytics': 'analytics dashboards and explorers',
    'Social & Media': 'social and media platforms',
    'Real-world assets': 'real-world asset (RWA) platforms that bring assets on-chain',
    'Staking & Launchpads': 'staking services and token launchpads',
    'Payments': 'payment tools and merchant services',
    'AI': 'AI projects',
    'Education': 'education projects',
    'Oracle': 'oracles that bring outside data, such as prices, onto Cardano',
}
for cat, ps in sorted(CATS.items()):
    path = f'/projects/category/{slug(cat)}.html'
    what = CAT_INTRO.get(cat, f'{cat.lower()} projects')
    title = f'Cardano {cat} projects ranked by Builder Score · ADASKET'
    desc = (f'{len(ps)} Cardano {what.split(",")[0]} that applied for Project Catalyst funding, ranked on what they build '
            f'and deliver: usage, funding record and delivery. Updated nightly.')
    others = ' · '.join(f'<a href="/projects/category/{slug(c)}.html">{esc(c)}</a>' for c in sorted(CATS) if c != cat)
    html = head(title, path, desc, priority='0.6',
                extra=ld(crumbs(('Home', '/'), ('Cardano projects', '/projects/'), (f'{cat} projects', path)))) + \
        header('/scoreboard.html') + f'''
<main id="main">
{page_head('Cardano projects · ' + esc(cat), f'Cardano {esc(cat)} projects', f'{len(ps)} Cardano {esc(what)}, ranked by Builder Score: what each team has built, how much it is used on-chain, and how it delivered on community funding. Price is never part of the score.')}
<section class="block" style="padding-top:24px"><div class="wrap">
{rows_table(ps)}
{DISCLAIMER}
<p class="small mt-24"><strong>Other categories:</strong> {others}</p>
<p class="small mt-16"><a href="/projects/">All Cardano projects</a> · <a href="/scoreboard.html">Builder Scoreboard</a></p>
</div></section>
</main>
''' + FOOTER
    write(path.lstrip('/'), html)


# ---------------------------------------------------------------- Directory
by_stage = {s: [p for p in LISTED if p['stage'] == s] for s in ('Early Mainnet', 'Testnet', 'Idea')}
cat_links = ' · '.join(f'<a href="/projects/category/{slug(c)}.html">{esc(c)} ({len(v)})</a>' for c, v in sorted(CATS.items()))
dir_html = head('Cardano projects directory: every funded Cardano project · ADASKET', '/projects/',
                f'A directory of {len(LISTED):,} Cardano projects that are live, on testnet or funded by Project Catalyst, '
                'with each one\'s Builder Score, on-chain activity and funding record. Updated nightly.', priority='0.9',
                extra=ld(crumbs(('Home', '/'), ('Cardano projects', '/projects/')),
                         {'@context': 'https://schema.org', '@type': 'CollectionPage', 'name': 'Cardano projects directory',
                          'url': SITE + '/projects/', 'dateModified': UPDATED})) + header('/scoreboard.html') + f'''
<main id="main">
{page_head('Updated nightly', 'Cardano projects directory', f'{len(LISTED):,} Cardano projects that are live on mainnet, running on testnet, or funded by Project Catalyst, ranked within each stage by Builder Score. Click a project for its score, on-chain activity and funding record.')}
<section class="block" style="padding-top:24px"><div class="wrap">
<p><strong>By category:</strong> {cat_links}</p>
<p class="mt-16"><strong>Jump to:</strong> <a href="#early-mainnet">Live on mainnet ({len(by_stage["Early Mainnet"])})</a> · <a href="#testnet">Testnet ({len(by_stage["Testnet"])})</a> · <a href="#funded-ideas">Funded ideas ({len(by_stage["Idea"])})</a></p>
<h2 id="early-mainnet" class="mt-24">Live on Cardano mainnet</h2>
{rows_table(by_stage["Early Mainnet"])}
<h2 id="testnet" class="mt-24">On testnet or with delivered milestones</h2>
{rows_table(by_stage["Testnet"])}
<h2 id="funded-ideas" class="mt-24">Funded ideas</h2>
{rows_table(by_stage["Idea"])}
{DISCLAIMER}
</div></section>
</main>
''' + FOOTER
write('projects/index.html', dir_html)


# ---------------------------------------------------------------- Learn
GUIDES = []


def guide(fname, title, h1, desc, kicker, body, updated='2026-12-17'):
    path = f'/learn/{fname}'
    GUIDES.append((path, h1, desc))
    art = {'@context': 'https://schema.org', '@type': 'Article', 'headline': h1, 'description': desc,
           'url': SITE + path, 'dateModified': updated, 'datePublished': '2026-12-17',
           'author': {'@type': 'Organization', 'name': 'ADASKET', 'url': SITE + '/'},
           'publisher': {'@type': 'Organization', 'name': 'ADASKET', 'logo': {'@type': 'ImageObject', 'url': SITE + '/assets/adasket-icon.png'}}}
    more = ''.join(f'<li><a href="{u}">{esc(t)}</a></li>' for u, t, _ in GUIDE_LIST if u != path)
    html = head(title, path, desc, priority='0.8', extra=ld(crumbs(('Home', '/'), ('Learn', '/learn/'), (h1, path)), art)) + \
        header('/learn/') + f'''
<main id="main">
<section class="page-head"><div class="wrap">
<p class="small"><a href="/learn/">Learn</a></p>
<p class="kicker mt-16">{kicker}</p>
<h1>{esc(h1)}</h1>
<p class="intro">{esc(desc)}</p>
<p class="small mt-16">Updated {updated}</p>
</div></section>
<section class="block" style="padding-top:24px"><div class="wrap split">
<article class="legal main">
{body}
<div class="callout mt-24"><strong>Not financial advice.</strong> This guide explains how things work. Crypto assets are volatile and can lose most or all of their value; decide for yourself.</div>
</article>
<div class="side"><div class="card"><h3>More guides</h3><ul class="list mt-16">{more}</ul></div>
<div class="card mt-24"><h3>Cardano projects</h3><p>Every funded Cardano project, ranked on what it builds.</p><a class="btn btn-ghost btn-sm mt-16" href="/projects/">Browse the directory</a></div></div>
</div></section>
</main>
''' + FOOTER
    write(path.lstrip('/'), html)


GUIDE_LIST = [
    ('/learn/cardano-projects-ranked.html', 'Cardano projects ranked by what they build', ''),
    ('/learn/what-is-a-cardano-index-token.html', 'What is a Cardano index token?', ''),
    ('/learn/how-ada-staking-works.html', 'How ADA staking works', ''),
    ('/learn/project-catalyst-explained.html', 'Project Catalyst explained', ''),
    ('/learn/cardano-defi-safety.html', 'How to stay safe in Cardano DeFi', ''),
    ('/learn/cardano-defi-glossary.html', 'Cardano DeFi glossary', ''),
    ('/learn/best-cardano-wallets.html', 'The best Cardano wallets, compared', ''),
    ('/learn/how-to-connect-a-cardano-wallet.html', 'How to connect a Cardano wallet', ''),
    ('/learn/cardano-hardware-wallets.html', 'Cardano hardware wallets', ''),
]

top_live = by_stage['Early Mainnet'][:15]
top_test = [p for p in by_stage['Testnet'] if p['id'] in PAGED][:10]
guide('cardano-projects-ranked.html', f'Cardano projects ranked by what they build ({UPDATED[:4] or "2026"}) · ADASKET',
      'Cardano projects ranked by what they build',
      'The top Cardano projects by Builder Score: a public ranking of what teams have built, how much their apps are used on-chain, and how they delivered on community funding. Updated nightly.',
      'Rankings · updated nightly', f'''
<h2>The top Cardano projects live on mainnet</h2>
<p>These are the highest-scoring Cardano projects that are live on mainnet, from ADASKET's <a href="/scoreboard.html">Builder Scoreboard</a>. The list is rebuilt every night from public data, so it changes as projects ship and grow.</p>
{rows_table(top_live)}
<h2>Top Cardano projects on testnet</h2>
<p>Projects with public code or delivered milestones that are not yet used on mainnet.</p>
{rows_table(top_test)}
<p class="mt-16">See every project in the <a href="/projects/">Cardano projects directory</a>, or by category: {cat_links}.</p>
<h2>How the Builder Score works</h2>
<p>The Builder Score rates each project from 0 to 100 on what it builds and delivers. <strong>Price is never part of the score</strong>, so a project can't buy its way up by pumping a token. It has five parts:</p>
<ul>
<li><strong>Build progress (35%):</strong> the share of its funded milestones a project has completed.</li>
<li><strong>Traction (25%):</strong> use on Cardano: transactions in the last 30 days and value locked, ranked against every other project with data.</li>
<li><strong>Delivery record (20%):</strong> of the funded proposals that have ended, the share that were completed.</li>
<li><strong>Capital efficiency (10%):</strong> what was delivered for the funding received. Not scored yet: it needs a manual review.</li>
<li><strong>Transparency (10%):</strong> public code and open-source status today; regular updates and disclosed wallets are planned.</li>
</ul>
<p>Today's scores are <strong>drafts</strong>: each one is worked out from the parts that have public data, and the page shows how much of the formula is covered. Penalties for missed milestones, long silences, unresolved security incidents and team tokens sold outside their vesting schedule are planned but not applied yet, because they need milestone due dates and update history. Projects are ranked within their stage (idea, testnet, early mainnet) so a new team isn't compared with one that has been live for years.</p>
<h2>Where the data comes from</h2>
<p>Project Catalyst records from the Catalyst Explorer, value locked from DefiLlama, 30-day transaction counts published with the cardano.org app list, and project details from public directories such as CardanoCube, ADAStack and Built on Cardano, collected automatically every night. The full data set is open on <a href="https://github.com/Andrew1531/adasket/tree/main/data">GitHub</a>. Scores are drafts until reviewed; if a project's data is wrong, email hello@adasket.net and it is fixed in public. Scores are never changed for payment.</p>
''', updated=UPDATED or '2026-12-17')

guide('what-is-a-cardano-index-token.html', 'What is a Cardano index token? · ADASKET', 'What is a Cardano index token?',
      'An index token holds a basket of Cardano tokens in one: how it works, how it differs from buying each token yourself, and what to check before using one.',
      'Guide · Cardano DeFi', '''
<h2>One token, a whole basket</h2>
<p>An index token is a single token that stands for a share of a basket of other tokens. Instead of buying five Cardano tokens one by one, rebalancing them and tracking each one, you hold one token whose value follows the whole basket. It is the same idea as an index fund, but run by a smart contract on the Cardano blockchain instead of by a fund manager.</p>
<h2>How it works on Cardano</h2>
<ul>
<li><strong>A vault holds the basket.</strong> A smart contract keeps the tokens in the basket, in set weights.</li>
<li><strong>You deposit, it mints.</strong> When you put ADA or the basket's tokens in, the contract mints index tokens for your share.</li>
<li><strong>You redeem, it burns.</strong> When you hand index tokens back, the contract burns them and pays you your share of every token in the vault.</li>
<li><strong>Rules decide what's in it.</strong> A public rulebook decides which tokens qualify, and the basket is rebalanced on a schedule.</li>
</ul>
<p>Because Cardano uses the eUTxO model, everything in the vault can be checked on the blockchain at any time: anyone can count what it holds.</p>
<h2>Index token vs. buying each token yourself</h2>
<ul>
<li><strong>Simpler:</strong> one transaction instead of many, and no manual rebalancing.</li>
<li><strong>Spread out:</strong> one project failing hurts less than if it were your only holding.</li>
<li><strong>Costs:</strong> an index usually charges a small yearly fee, and every trade has DEX costs.</li>
<li><strong>Less choice:</strong> you get the basket the rules pick, not your own picks.</li>
</ul>
<h2>What to check before you use one</h2>
<ul>
<li><strong>Is it non-custodial?</strong> You should always be able to withdraw your share yourself, without anyone's permission.</li>
<li><strong>Is the contract audited</strong> by an independent firm, with the report published?</li>
<li><strong>Are the rules public?</strong> Which tokens qualify, how often it rebalances, and who can change the rules.</li>
<li><strong>What are the fees,</strong> and is there a hard cap on them in the contract?</li>
<li><strong>Where do prices come from?</strong> Good designs check more than one price source before trading.</li>
</ul>
<h2>The ADASKET Top 5 Index</h2>
<p>ADASKET is building a <a href="/top5.html">Cardano Top 5 Index</a>: one token for five working Cardano platforms plus staked ADA, chosen by an eleven-rule public rulebook, with a 0.25% yearly fee capped at 0.50% in the contract and withdrawals that never need permission. It is in development and not live yet; read the <a href="/whitepaper.html">whitepaper</a> for the full design.</p>
''')

guide('how-ada-staking-works.html', 'How ADA staking works: rewards, epochs and pools · ADASKET', 'How ADA staking works',
      'A plain-English guide to staking ADA on Cardano: delegating to a stake pool, the 2 ADA deposit, epochs, when rewards arrive and how to choose a pool.',
      'Guide · Staking', '''
<h2>Staking in one paragraph</h2>
<p>Staking ADA means delegating it to a stake pool, a server run by an operator that helps produce Cardano blocks. Your ADA never leaves your wallet, there is no lock-up, and you can spend it at any time. In return for helping secure the network, you earn a share of the rewards the pool earns.</p>
<h2>How to start</h2>
<ol>
<li>Use a wallet you control, such as Lace, Eternl, VESPR or Daedalus, or a hardware wallet like Ledger, Trezor or Keystone. See <a href="/learn/best-cardano-wallets.html">the best Cardano wallets</a>.</li>
<li>Open the wallet's staking section and pick a pool by its ticker.</li>
<li>Confirm the delegation. The first time, the wallet registers your stake key, which needs a <strong>2 ADA deposit</strong> (you get it back when you stop staking) plus a small network fee.</li>
</ol>
<h2>When rewards arrive</h2>
<p>Cardano runs in <strong>epochs of 5 days</strong>. A new delegation goes through a snapshot before it starts earning, so the first rewards usually arrive about <strong>15 to 20 days</strong> after you delegate. After that, rewards arrive every epoch and are added to your staked balance automatically, so they compound.</p>
<h2>How to choose a stake pool</h2>
<ul>
<li><strong>Not saturated:</strong> a pool that is too large earns less per ADA. Wallets show how full each pool is.</li>
<li><strong>Fees:</strong> pools take a fixed fee and a margin (a percentage) from the rewards before sharing the rest.</li>
<li><strong>Reliability:</strong> a track record of producing the blocks it is expected to.</li>
<li><strong>Pledge:</strong> how much of the operator's own ADA is in the pool, a sign of commitment.</li>
<li><strong>Decentralization:</strong> spreading stake across many smaller independent pools keeps Cardano decentralized.</li>
</ul>
<h2>Risks to know</h2>
<p>Delegators can't be slashed on Cardano: your ADA is not at risk from the pool's mistakes. The real risks are the price of ADA itself and scams: no pool, wallet or support agent ever needs your recovery phrase. See <a href="/learn/cardano-defi-safety.html">how to stay safe</a>.</p>
<h2>Staking inside an index</h2>
<p>ADASKET's planned <a href="/top5.html">Top 5 Index</a> keeps part of its basket in staked ADA, delegated to independent pools chosen by published rules, so holders earn staking rewards through the index. <a href="/whitepaper.html">Read the design</a>.</p>
''')

guide('project-catalyst-explained.html', 'Project Catalyst explained: Cardano\'s community fund · ADASKET', 'Project Catalyst explained',
      'How Cardano\'s community innovation fund works: proposals, community review, ADA-holder voting and milestone payments, and how to check what a funded project delivered.',
      'Guide · Cardano funding', f'''
<h2>What Project Catalyst is</h2>
<p>Project Catalyst is Cardano's community innovation fund. Since 2020, teams have proposed projects (developer tools, apps, integrations, community work) and ADA holders have decided which ones get funded from Cardano's treasury. It ran in numbered rounds called funds, up to Fund 14.</p>
<h2>What changed in 2026</h2>
<ul>
<li><strong>New steward:</strong> running Catalyst moved from Input Output to the Cardano Foundation in 2026.</li>
<li><strong>Funds 15 and 16 did not run as planned.</strong> The ADA set aside for them was returned to Cardano's treasury.</li>
<li><strong>A smaller Catalyst Pilot</strong> opened in August 2026. Proposals were chosen by a panel of community experts instead of a public ADA-holder vote, and most payments are tied to how much each project is actually used after launch.</li>
<li><strong>Treasury funding now goes through on-chain governance:</strong> large withdrawals from Cardano's treasury need approval from DReps, the delegated representatives ADA holders choose.</li>
</ul>
<h2>How the classic rounds worked (Funds 1 to 14)</h2>
<ol>
<li><strong>Proposals:</strong> teams submit a proposal with a budget, milestones and a team description.</li>
<li><strong>Community review:</strong> reviewers assess proposals for impact, feasibility and value for money.</li>
<li><strong>Voting:</strong> registered ADA holders vote on the proposals they want funded.</li>
<li><strong>Milestones:</strong> funded teams are paid as they deliver agreed milestones, and report on their progress.</li>
</ol>
<p>The program keeps evolving, so always check <a href="https://projectcatalyst.io" rel="noopener">projectcatalyst.io</a> and the Cardano Foundation's announcements for the current round and its rules.</p>
<h2>How to check what a funded project delivered</h2>
<p>Every proposal, its budget and its status are public. ADASKET's <a href="/scoreboard.html">Builder Scoreboard</a> brings this together for {len(LISTED):,} Cardano projects: how many proposals each submitted, how many were funded and completed, and whether the project is now used on-chain. Look up any project in the <a href="/projects/">directory</a>.</p>
<h2>Why delivery matters</h2>
<p>Funding is a promise; delivery is the result. A project that completed several funded proposals and now has real users is a different bet from one that was funded once and went quiet. That is why ADASKET's Builder Score weighs delivery and real use, and never price.</p>
''', updated='2026-12-22')

guide('cardano-defi-safety.html', 'How to stay safe in Cardano DeFi · ADASKET', 'How to stay safe in Cardano DeFi',
      'Practical rules for using Cardano DeFi safely: protecting your recovery phrase, checking token policy IDs, spotting fake sites and reading what you sign.',
      'Guide · Safety', '''
<h2>The one rule</h2>
<p><strong>Never share your recovery phrase</strong> (the 15 or 24 words). No wallet, exchange, support agent, airdrop or project ever needs it. Anyone who asks for it is trying to take your funds.</p>
<h2>Before you connect a wallet</h2>
<ul>
<li><strong>Check the address bar.</strong> Fake sites copy real ones with one letter changed. Bookmark the sites you use.</li>
<li><strong>Use official links only,</strong> from the project's own X account, GitHub or documentation, never from a DM.</li>
<li><strong>Be wary of urgency.</strong> "Claim now", "your wallet is at risk" and surprise airdrops are classic scams.</li>
</ul>
<h2>Before you sign</h2>
<ul>
<li><strong>Read the summary your wallet shows:</strong> what leaves your wallet and what comes back. If it doesn't match what you expect, reject it.</li>
<li><strong>Check token policy IDs.</strong> Anyone can mint a token with any name. The policy ID is what identifies the real one; check it on a block explorer or the project's site.</li>
<li><strong>Use a hardware wallet</strong> (Ledger, Trezor, Keystone) for larger amounts, so a hacked computer can't sign for you.</li>
</ul>
<h2>Before you deposit into a protocol</h2>
<ul>
<li><strong>Is it audited,</strong> with the report published, and has the code been running safely for a while?</li>
<li><strong>Can you always withdraw?</strong> Non-custodial protocols let you leave without anyone's permission.</li>
<li><strong>Who can change the rules,</strong> and is there a delay before changes apply so you can leave first?</li>
<li><strong>Start small.</strong> Try a small amount before moving more.</li>
</ul>
<h2>How ADASKET handles this</h2>
<p>ADASKET never asks for a password or recovery phrase: your wallet is your login. Withdrawals never need permission, settings changes wait 7 days in public, and every vault can be checked on the <a href="/proof-of-vault.html">Proof of Vault</a> page. ADASKET is in development and accepts no deposits yet; anyone asking you to send funds to ADASKET today is not us.</p>
''')

GLOSSARY = [
    ('ADA', 'Cardano\'s native cryptocurrency, used for fees, staking and governance. One ADA is one million lovelace.'),
    ('Aiken', 'A programming language for writing Cardano smart contracts. ADASKET\'s contracts are written in Aiken.'),
    ('Audit', 'An independent security review of smart contract code, ideally with a published report.'),
    ('Builder Score', 'ADASKET\'s 0–100 rating of a Cardano project on what it builds and delivers; price is never part of it.'),
    ('CIP', 'Cardano Improvement Proposal: a public standard, such as CIP-30 for wallet connections or CIP-68 for token metadata.'),
    ('DEX', 'Decentralized exchange: swap tokens straight from your wallet through a smart contract, with no company holding your funds.'),
    ('DRep', 'Delegated representative: someone ADA holders delegate their governance votes to.'),
    ('Epoch', 'A 5-day period on Cardano. Staking rewards are calculated and paid per epoch.'),
    ('eUTxO', 'Extended Unspent Transaction Output, Cardano\'s accounting model. It makes transaction results predictable before you sign.'),
    ('Faucet', 'A site that gives out free testnet ADA so you can try apps without using mainnet ADA.'),
    ('Index token', 'One token that stands for a share of a basket of tokens. See <a href="/learn/what-is-a-cardano-index-token.html">what is a Cardano index token</a>.'),
    ('Liquidity pool', 'Tokens locked in a DEX contract so others can trade against them. Liquidity providers earn trading fees.'),
    ('Lovelace', 'The smallest unit of ADA: 1 ADA = 1,000,000 lovelace.'),
    ('Mainnet', 'The live Cardano network, where transactions use mainnet ADA.'),
    ('Native token', 'Any token on Cardano other than ADA. Cardano handles them at the ledger level, without a separate token contract.'),
    ('Non-custodial', 'You keep control of your funds and keys; no company can move them for you.'),
    ('Oracle', 'A service that brings outside data, such as token prices, onto the blockchain for smart contracts to use.'),
    ('Plutus', 'Cardano\'s smart contract platform. Languages like Aiken compile to Plutus.'),
    ('Policy ID', 'The unique identifier of a Cardano token\'s minting rules. Two tokens can share a name, never a policy ID.'),
    ('Preview testnet', 'A Cardano test network for trying apps with free testnet ADA. ADASKET\'s public testnet will run on Preview.'),
    ('Project Catalyst', 'Cardano\'s community innovation fund. See <a href="/learn/project-catalyst-explained.html">Project Catalyst explained</a>.'),
    ('Recovery phrase', 'The 15 or 24 words that restore your wallet. Never share them with anyone.'),
    ('Saturation', 'The point where a stake pool is too large and rewards per ADA start to fall.'),
    ('Slippage', 'The difference between the price you expect and the price you get on a trade.'),
    ('Smart contract', 'A program on the blockchain that holds and moves funds by fixed rules.'),
    ('Stake pool', 'A server run by an operator that produces Cardano blocks. ADA holders delegate to pools to earn rewards.'),
    ('Staking', 'Delegating ADA to a stake pool to help secure Cardano and earn rewards. See <a href="/learn/how-ada-staking-works.html">how ADA staking works</a>.'),
    ('Timelock', 'A rule that makes a change wait a set time before it can apply, giving users time to react.'),
    ('TVL', 'Total value locked: the value of the tokens held in a protocol\'s smart contracts.'),
    ('Wallet', 'An app or device that holds your keys and signs transactions, such as Lace, Eternl, VESPR or a Ledger. See <a href="/learn/best-cardano-wallets.html">the best Cardano wallets</a>.'),
]
gl = '\n'.join(f'<h3 id="{slug(t)}">{esc(t)}</h3><p>{d}</p>' for t, d in GLOSSARY)
guide('cardano-defi-glossary.html', f'Cardano DeFi glossary: {len(GLOSSARY)} terms explained · ADASKET', 'Cardano DeFi glossary',
      'Plain-English definitions of the Cardano and DeFi terms you\'ll meet: eUTxO, epochs, stake pools, policy IDs, DEXs, oracles, TVL and more.',
      'Guide · Glossary', '<p>' + ' · '.join(f'<a href="#{slug(t)}">{esc(t)}</a>' for t, _ in GLOSSARY) + '</p>\n' + gl)

# ---------------------------------------------------------------- Wallet guides
WALLETS = [
    # name, type, platforms, hardware, best for, url
    ('Lace', 'Light wallet by Input Output (IOG)', 'Browser extension, iOS, Android', 'Ledger, Trezor, Keystone',
     'An all-round first wallet; Lace 2.0 also holds Bitcoin and Midnight', 'https://www.lace.io'),
    ('Eternl', 'Light wallet by Tastenkunst', 'Browser extension, iOS, Android', 'Ledger, Trezor, Keystone',
     'Power users: sub-accounts, multi-sig, in-wallet swaps, governance', 'https://eternl.io'),
    ('VESPR', 'Mobile-first light wallet', 'iOS, Android, browser extension', 'Ledger, Keystone',
     'Beginners who mostly use their phone', 'https://vespr.xyz'),
    ('Typhon', 'Light wallet from the makers of Cardanoscan', 'Browser extension, web', 'Ledger, Trezor',
     'Desktop users who want a fast, clean extension', 'https://typhonwallet.io'),
    ('Begin', 'Light wallet with payment links', 'Browser extension, iOS, Android', 'Ledger, Keystone',
     'Sending and requesting ADA with links and usernames', 'https://begin.is'),
    ('Daedalus', 'Full-node wallet by Input Output (IOG)', 'Desktop (Windows, macOS, Linux)', 'Ledger, Trezor',
     'Running your own copy of the chain; needs lots of disk space and sync time', 'https://daedaluswallet.io'),
]
_wrows = ''.join(f'<tr><td><strong>{esc(n)}</strong><br><span class="small">{esc(t)}</span></td><td>{esc(p)}</td><td>{esc(h)}</td><td>{esc(b)}</td></tr>'
                 for n, t, p, h, b, u in WALLETS)
WALLET_TABLE = f'''<div class="table-wrap"><table>
<thead><tr><th>Wallet</th><th>Where it runs</th><th>Hardware wallets</th><th>Best for</th></tr></thead>
<tbody>{_wrows}</tbody></table></div>'''
WALLET_LINKS = ' · '.join(f'<a href="{u}" rel="nofollow noopener">{esc(n)}</a>' for n, t, p, h, b, u in WALLETS)

guide('best-cardano-wallets.html', 'Best Cardano wallets in 2026, compared · ADASKET', 'The best Cardano wallets, compared',
      'Lace, Eternl, VESPR, Typhon, Begin and Daedalus side by side: where each runs, which hardware wallets it pairs with, who it suits, and how to choose a safe ADA wallet.',
      'Guide · Wallets', f'''
<h2>The short answer</h2>
<p>For most people, a <strong>Cardano-native light wallet</strong> is the right start: it is free, sets up in minutes, stakes ADA, and connects to Cardano apps. <strong>Lace</strong> and <strong>Eternl</strong> are the two most widely supported on desktop, <strong>VESPR</strong> is the easiest on a phone, and once you hold more than you would be comfortable losing, pair your wallet with a <a href="/learn/cardano-hardware-wallets.html">hardware wallet</a> such as a Ledger, Trezor or Keystone.</p>
<p>No one paid to be on this page, and the order is not a ranking. Every wallet here is <strong>non-custodial</strong>: only you hold the keys.</p>
<h2>Cardano wallets side by side</h2>
{WALLET_TABLE}
<p class="small">Official sites: {WALLET_LINKS}. Always install from the official site or the official app store listing; fake wallet apps are a common scam.</p>
<h2>Light wallet, full-node wallet, hardware wallet</h2>
<ul>
<li><strong>Light wallets</strong> (Lace, Eternl, VESPR, Typhon, Begin) read the blockchain through a server, so they open instantly. Your keys stay on your device.</li>
<li><strong>Full-node wallets</strong> (Daedalus) download and check the whole Cardano blockchain yourself. Most trust-minimizing, but slow to sync and heavy on disk.</li>
<li><strong>Hardware wallets</strong> (Ledger, Trezor, Keystone) keep your keys on a separate device that signs each transaction. You use them <em>through</em> a light wallet. See <a href="/learn/cardano-hardware-wallets.html">Cardano hardware wallets</a>.</li>
</ul>
<h2>How to choose a Cardano wallet</h2>
<ul>
<li><strong>Cardano-native or multi-chain?</strong> Cardano-native wallets support native tokens, NFTs, staking, governance and Cardano apps fully. Multi-chain apps often only send and receive ADA.</li>
<li><strong>Where will you use it?</strong> On a laptop, pick a browser extension; mostly on your phone, pick a mobile-first wallet.</li>
<li><strong>Does it connect to apps?</strong> To use Cardano DEXs, lending or ADASKET, the wallet needs a dApp connector (the CIP-30 standard). Every light wallet above has one.</li>
<li><strong>Hardware wallet support:</strong> check that it pairs with the device you own or plan to buy.</li>
<li><strong>Track record:</strong> prefer open-source wallets with a long history, public audits and an active team.</li>
</ul>
<h2>What happened to Yoroi?</h2>
<p>Yoroi, long one of Cardano's main light wallets, was renamed <strong>SecondFi</strong> by EMURGO in April 2026. In June 2026 SecondFi suffered a wallet-draining exploit affecting several hundred wallets, and EMURGO set out a plan to return funds. If you still use a Yoroi or SecondFi wallet, check EMURGO's official announcements and consider moving to a fresh wallet with a new recovery phrase.</p>
<h2>Keep your wallet safe</h2>
<ul>
<li><strong>Write your recovery phrase on paper</strong> and keep it offline. Never type it into a website, a chat or a "support" form.</li>
<li><strong>No real wallet, app or support agent will ever ask for it.</strong> Anyone who does is trying to steal your funds.</li>
<li><strong>Read what you sign.</strong> Connecting a wallet is free and harmless; a transaction that moves your tokens is not. See <a href="/learn/how-to-connect-a-cardano-wallet.html">how connecting a wallet works</a>.</li>
<li>More in <a href="/learn/cardano-defi-safety.html">how to stay safe in Cardano DeFi</a>.</li>
</ul>
<h2>Staking from your wallet</h2>
<p>Every wallet in the table can stake ADA: you delegate to a stake pool, your ADA never leaves your wallet, and rewards arrive every five-day epoch. Read <a href="/learn/how-ada-staking-works.html">how ADA staking works</a>.</p>
''', updated='2026-12-18')

guide('how-to-connect-a-cardano-wallet.html', 'How to connect a Cardano wallet to a dApp, safely · ADASKET', 'How to connect a Cardano wallet',
      'What happens when you connect Lace, Eternl, VESPR or another Cardano wallet to an app: the connect prompt, signing a message, signing a transaction, and the red flags to watch for.',
      'Guide · Wallets', '''
<h2>Connecting is not paying</h2>
<p>Cardano apps talk to your wallet through a shared standard called <strong>CIP-30</strong>. When you press "Connect wallet" on a site, your wallet asks whether to let that site see your public addresses and balance. Connecting <strong>can't move your funds</strong>. Only a transaction you sign can.</p>
<h2>The three prompts you'll see</h2>
<ol>
<li><strong>Connect:</strong> the site asks to see your addresses. Check the site address in the prompt matches the site you meant to visit, then approve.</li>
<li><strong>Sign a message:</strong> the site asks you to sign a short piece of text to prove you own the wallet, instead of a password. It is free and moves nothing. Read the text: it should say what it is for.</li>
<li><strong>Sign a transaction:</strong> this one does move assets and costs a small network fee. Your wallet shows exactly what leaves and what arrives. If the amounts don't match what you expected, reject it.</li>
</ol>
<h2>Step by step</h2>
<ol>
<li>Install a Cardano wallet from its official site, such as Lace, Eternl, Typhon or Begin as a browser extension, or VESPR on mobile. See <a href="/learn/best-cardano-wallets.html">the wallets compared</a>.</li>
<li>Open the app and choose <strong>Connect wallet</strong>, then pick your wallet from the list.</li>
<li>Approve the connection in the wallet pop-up. On mobile, use the wallet's built-in browser or a QR or WalletConnect-style link if the app offers one.</li>
<li>Using a Ledger, Trezor or Keystone? Connect the light wallet that holds your hardware account; each signature is then confirmed on the device. See <a href="/learn/cardano-hardware-wallets.html">hardware wallets</a>.</li>
<li>When you're done, you can remove the site under your wallet's connected apps or dApp settings.</li>
</ol>
<h2>Red flags</h2>
<ul>
<li>A site or person asks for your <strong>recovery phrase</strong>. Always a scam.</li>
<li>A "free airdrop" or "wallet validation" that needs you to sign a transaction.</li>
<li>A transaction that sends far more than you expected, or sends tokens you didn't mean to touch.</li>
<li>A look-alike web address. Bookmark the apps you use.</li>
</ul>
<h2>Connecting to ADASKET</h2>
<p>ADASKET uses wallet-only sign-in: no username, password or email. You connect your wallet and sign one free message. Deposits will need a signed transaction that shows the ADA you send and the ADASKET5 tokens you receive. Nothing is live on mainnet yet, and no mainnet deposits open until an independent audit is published; follow progress on the <a href="/testnet.html">testnet page</a>.</p>
''', updated='2026-12-18')

guide('cardano-hardware-wallets.html', 'Cardano hardware wallets: Ledger, Trezor and Keystone · ADASKET', 'Cardano hardware wallets',
      'How to keep ADA on a Ledger, Trezor or Keystone: which Cardano wallets they pair with, how staking and dApps work with a hardware wallet, and what to watch out for.',
      'Guide · Wallets', '''
<h2>Why use a hardware wallet</h2>
<p>A hardware wallet keeps your Cardano keys on a small separate device. Your computer or phone prepares a transaction, but only the device can sign it, after you check and confirm it on its own screen. Malware on your computer can't sign for you. For any balance you couldn't afford to lose, it is the strongest everyday protection.</p>
<h2>Devices that support Cardano</h2>
<ul>
<li><strong>Ledger</strong> (Nano S Plus, Nano X, Stax, Flex): install the Cardano app on the device, then pair it with a Cardano wallet.</li>
<li><strong>Trezor</strong> (Model T, Safe 3, Safe 5): Cardano support is built in.</li>
<li><strong>Keystone</strong> (Keystone 3 Pro): air-gapped, signs by scanning QR codes, so it never plugs into your computer.</li>
</ul>
<h2>Which Cardano wallets they pair with</h2>
<p>You use a hardware wallet <em>through</em> a Cardano software wallet, which shows your balance, stakes and connects to apps:</p>
<ul>
<li><strong>Lace:</strong> Ledger, Trezor and Keystone.</li>
<li><strong>Eternl:</strong> Ledger, Trezor and Keystone.</li>
<li><strong>Typhon:</strong> Ledger and Trezor.</li>
<li><strong>VESPR</strong> and <strong>Begin:</strong> Ledger and Keystone.</li>
<li><strong>Daedalus:</strong> Ledger and Trezor.</li>
</ul>
<p>Support changes as wallets update, so check the wallet's own help pages before you buy. Compare the wallets in <a href="/learn/best-cardano-wallets.html">the best Cardano wallets</a>.</p>
<h2>Set up, step by step</h2>
<ol>
<li>Buy the device only from the maker's official store, never second-hand.</li>
<li>Set it up on the device itself and write the recovery phrase on paper. Never photograph it or type it anywhere.</li>
<li>For Ledger, install the Cardano app with Ledger's own app.</li>
<li>In your Cardano wallet, choose <strong>Add wallet → Hardware wallet</strong> and follow the prompts (USB for Ledger and Trezor, QR codes for Keystone).</li>
<li>Send a small test amount first, then the rest.</li>
</ol>
<h2>Staking and apps with a hardware wallet</h2>
<p>Staking works the same as with any wallet: delegate to a pool from the software wallet and confirm on the device. Your ADA keeps earning rewards every epoch and never leaves your control. Cardano apps work too: when an app asks you to sign, the request goes to the device, and you check the amounts on its screen. See <a href="/learn/how-ada-staking-works.html">how ADA staking works</a> and <a href="/learn/how-to-connect-a-cardano-wallet.html">how connecting a wallet works</a>.</p>
<h2>Things to watch for</h2>
<ul>
<li>Some complex smart-contract transactions show less detail on a small screen; read what the device shows and reject anything you don't recognise.</li>
<li>Your recovery phrase is the real backup. If you lose the device, the phrase restores everything; if someone gets the phrase, they get everything.</li>
<li>Keep the device's firmware and the Cardano app up to date from the maker's official software.</li>
</ul>
''', updated='2026-12-18')

learn_html = head('Learn Cardano DeFi: guides on staking, index tokens and projects · ADASKET', '/learn/',
                  'Plain-English guides to Cardano: how ADA staking works, what an index token is, Project Catalyst, staying safe in DeFi, and the top Cardano projects ranked.',
                  priority='0.8', extra=ld(crumbs(('Home', '/'), ('Learn', '/learn/')))) + header('/learn/') + f'''
<main id="main">
{page_head('Learn', 'Learn Cardano DeFi', 'Plain-English guides to staking, index tokens, community funding and staying safe on Cardano, plus a nightly ranking of the projects that are actually building.')}
<section class="block" style="padding-top:24px"><div class="wrap"><div class="grid grid-2">
{''.join(f'<a class="card" href="{u}" style="display:block;text-decoration:none;color:inherit"><h2 style="font-size:20px">{esc(t)}</h2><p>{esc(d)}</p></a>' for u, t, d in GUIDES)}
</div></div></section>
</main>
''' + FOOTER
write('learn/index.html', learn_html)


# ---------------------------------------------------------------- 404, robots.txt, sitemap
write('404.html', head('Page not found · ADASKET', '/404.html', 'This page does not exist.',
                       extra='<meta name="robots" content="noindex">\n') + header('') + f'''
<main id="main">
{page_head('404', 'Page not found', 'That page doesn\'t exist or has moved.')}
<section class="block" style="padding-top:24px"><div class="wrap">
<p><a href="/">Home</a> · <a href="/projects/">Cardano projects</a> · <a href="/scoreboard.html">Builder Scoreboard</a> · <a href="/top5.html">Top 5 Index</a> · <a href="/learn/">Learn</a></p>
</div></section>
</main>
''' + FOOTER)

write('robots.txt', f'User-agent: *\nAllow: /\nDisallow: /contracts/\nDisallow: /indexer/\nDisallow: /site/\n\nSitemap: {SITE}/sitemap.xml\n')


# ---------------------------------------------------------------- Whitepaper page (Jekyll renders the markdown)
write('whitepaper.md', '''---
layout: default
title: ADASKET Whitepaper
permalink: /whitepaper.html
---

<p><a href="/">← Back to adasket.net</a></p>

{% include_relative WHITEPAPER.md %}
''')
PAGES.append(('/whitepaper.html', '0.8'))

# ---------------------------------------------------------------- Sitemap
_seen = set()
_urls = []
for _path, _prio in PAGES:
    if _path in _seen or _path == '/404.html':
        continue
    _seen.add(_path)
    _lm = f'<lastmod>{UPDATED}</lastmod>' if _path.startswith('/projects/') or _path in ('/learn/cardano-projects-ranked.html', '/scoreboard.html') else ''
    _urls.append(f'<url><loc>{SITE}{_path}</loc>{_lm}<priority>{_prio}</priority></url>')
write('sitemap.xml', '<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
      + '\n'.join(_urls) + '\n</urlset>\n')
print('written', len(_urls), 'urls in the sitemap')