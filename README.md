<p align="center">
  <img src="assets/adasket-logo.jpg" alt="ADASKET, The Cardano Market" width="640">
</p>

# ADASKET

**The Cardano Market: invest in Cardano projects and get things built.**

ADASKET is a crypto-only, non-custodial investment platform built directly on Cardano. Users keep control of their funds at all times, and everything runs on Cardano Layer 1. There is no fiat anywhere in the platform.

ADASKET is a project of **LAD MEDIA** ([ladmedia.co](https://ladmedia.co)). LAD MEDIA builds the platform; ADASKET is its architecture, design, engineering and brand.

> **Status:** Early design stage. Whitepaper draft v0.10 is open for community feedback. Nothing is live on mainnet, and no deposits are accepted.

---

## What ADASKET will do

| Phase | Product | What you get |
|---|---|---|
| **1** | **Cardano Top 5 Index** | One token holding a basket of leading Cardano projects, with ADA staking rewards built in |
| **2** | **Build Your Own Basket** | Choose your own tokens and weights, using tokens you already hold |
| **3** | **The Marketplace** | Project profiles, public listing standards and multiple indexes |
| **4** | **Go Public** | Fund new Cardano projects through milestone-protected escrow, so builders are paid only as they deliver |

## Core principles

- **Non-custodial:** smart contracts hold the assets, never the team.
- **Cardano Layer 1 only:** no sidechains, no bridges.
- **Crypto only:** no fiat.
- **Rules, not discretion:** index membership follows a published rulebook.
- **Audit before mainnet ADA:** no mainnet deposits until an independent audit is complete.
- **Wallet-only access:** no usernames, passwords or personal data. Your wallet is your account.
- **Guaranteed exit:** withdrawals always work, even if the team or website goes offline.
- **Sustainable:** a small protocol fee from day one, with no dependence on treasury votes.

## Read the whitepaper

📄 **[WHITEPAPER.md](./WHITEPAPER.md)**: the full design, rulebook, architecture, roadmap and risks.

## Official channels

- 🌐 Website: [adasket.net](https://adasket.net)
- 𝕏 X: [@adasket_](https://x.com/adasket_)
- GitHub: [Andrew1531/adasket](https://github.com/Andrew1531/adasket)

Anything claiming to be ADASKET elsewhere is not official.

## Give feedback

Everything here is a draft, and community input changes it. [Open an issue](https://github.com/Andrew1531/adasket/issues/new/choose) and pick one:

- **Whitepaper feedback:** suggest a change to any part of the plan.
- **Fix my project's data:** your project is missing, merged with another, in the wrong stage, or shows wrong numbers on the Builder Scoreboard. Scores are never changed for payment.
- **Suggest a Top 5 Index candidate:** propose a Cardano platform and show which entry rules it meets (whitepaper Section 5.3).

## Contracts

The Top 5 Index contracts are written in [Aiken](https://aiken-lang.org) in [`contracts/`](contracts). Built and tested so far (90 tests): the vault and its ADASKET5 receipt token, batching, ADASKET as the only signer with independent stake pool operators approving every bigger action, withdrawals that never need approval, basket tokens, the approved-token list with a 7-day delay, the service fee capped at 0.50% a year, two-source price checks (Orcfax and a DEX pool) and the safety pause. See the [contracts plan](docs/contracts-plan.md) for what comes next. No mainnet ADA or tokens go in until an independent audit is published.

## Open data

The [indexer](indexer) collects public data on Cardano projects every day and publishes it in [`data/`](data): the project directory, the Builder Scoreboard (by stage), and a report on each data source. Stages and scores are automatic drafts until reviewed.

## Roadmap at a glance

1. Whitepaper and index rulebook ✓
2. Testnet MVP (Aiken smart contracts, testnet ADA only) ← **we are here**
3. Funding and company setup
4. Independent security audit
5. Guarded mainnet launch of the Cardano Top 5 Index
6. Growth, then Phases 2–4

## Disclaimer

ADASKET is in development. Nothing in this repository is financial advice or an offer of any investment. Crypto assets are volatile and can lose most or all of their value.

## License

Apache-2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE). Copyright 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA.
