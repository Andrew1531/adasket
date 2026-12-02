# ADASKET indexer

Collects public data about Cardano projects and builds the JSON feeds behind
adasket.net: the project directory and the **Builder Scoreboard**, which lists every
Cardano project that has publicly applied for community funding.

Plain Node.js (20+), no dependencies. It runs nightly on GitHub Actions and commits the
results to `/data`, which GitHub Pages serves at `https://adasket.net/data/...`.

## Sources

| Source | What it adds | How it's read |
|---|---|---|
| **Project Catalyst** via [Catalyst Explorer](https://www.catalystexplorer.com) | Every funding application: amount asked for and received, status, milestones. Decides who is on the Scoreboard. | Free public API (`/api/v1/proposals`) |
| [cardano.org/apps](https://cardano.org/apps) | Curated apps live on mainnet, 30-day on-chain transaction counts | Open-source data files on GitHub (Apache-2.0) |
| [ADAStack](https://adastack.io) | ~700 projects with GitHub links and categories | Open-source data file on GitHub (MIT) |
| [Essential Cardano](https://github.com/IntersectMBO/essential-cardano) | Names by category, plus a "Project Catalyst Startups" list | Open-source Markdown file (Apache-2.0). Not updated since mid-2024. |
| [DefiLlama](https://defillama.com/chain/Cardano) | Value locked (TVL) on Cardano | Free public API |
| [CardanoCube](https://www.cardanocube.com) | 650+ projects with descriptions | Polite page reading: obeys robots.txt, uses the sitemap, 2+ seconds between pages |
| [Built on Cardano](https://www.builtoncardano.com) | Projects by vertical | Same polite page reading |
| DappRadar, TapTools | Active wallets, token markets | Paid API keys. Off until `DAPPRADAR_API_KEY` / `TAPTOOLS_API_KEY` secrets are added. |

Ask CardanoCube and Built on Cardano for permission or a data export before relying on
them in production. If either says no, run with `--skip cardanocube,builtoncardano`.

## Run it

```bash
cd indexer
npm test                                   # tests use saved real files, no network
node src/run.js                            # every source, writes ../data
node src/run.js --only catalyst,defillama  # just some sources
node src/run.js --max-pages 50 --dry       # try the page readers without writing
node src/run.js --from-cache               # rebuild feeds from data/raw only
```

If a source is down, the last good copy in `data/raw/` is used and `data/sources.json`
says so.

## Output

- `data/projects.json`: every project, merged across sources (same website or same name = same project).
- `data/scoreboard.json`: projects that applied for community funding, ranked inside their stage.
- `data/sources.json`: what each source returned on the last run.

## How stage and score are worked out

**Stage** comes from evidence only, and every stage is marked `stageReviewed: false` until a person checks it:

- **Early Mainnet**: listed as live on cardano.org, or has on-chain transactions or value locked.
- **Testnet**: public code, or at least one delivered Catalyst milestone.
- **Idea**: none of the above found yet.

**Builder Score** follows the whitepaper draft (§8.4). Only parts backed by public data are filled in:

| Part | Weight | Data used |
|---|---|---|
| Build progress | 35% | Catalyst milestones delivered ÷ milestones planned |
| Traction | 25% | 30-day transactions and TVL, ranked against other projects |
| Delivery record | 20% | Finished funded proposals that were completed |
| Capital efficiency | 10% | Not automated: needs a person to review outputs vs. funds |
| Transparency | 10% | Public code (50) + marked open source (50) |
| Penalties | | Not applied yet: needs milestone due dates and update history |

Each score is `provisional`, with `coverage` showing what share of the formula is backed
by data. A project with only the transparency part has no score yet. Price is never an input.
