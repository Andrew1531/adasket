# Contracts plan (Aiken)

The build plan for ADASKET's first audited product, the Top 5 Index. The code lives in [`contracts/`](../contracts).

## What ADASKET is

ADASKET, The Cardano Market, is a non-custodial platform on Cardano mainnet:

1. **Top 5 Index:** one token backed by Cardano's top working platforms, plus staked ADA.
2. **Builder Scoreboard:** every project that applies for community funding, ranked on what it ships. Price never counts.
3. **Go Public (later):** the community funds builders directly through milestone escrow.

The [whitepaper](../WHITEPAPER.md) (draft v0.10) covers the design. Website and app screens, the open-data indexer, and the plan are done. **The contracts are being built now.**

## Testnet MVP on Preview

The testnet is **Preview**, not Preprod: Orcfax, the oracle we use, publishes its test price feeds on Preview.

| Piece | Details | Whitepaper |
|---|---|---|
| Index vault validator | Holds the basket; deposit, redeem and rebalance rules; size limits on rebalance trades | §5.3, §9.1 |
| Share token | Index tokens minted and burned against the vault (CIP-0113 if ready, otherwise a standard minting policy), NAV metadata via CIP-68 | §9.1 |
| Request-and-batch flow | Users submit requests; open, permissionless batchers settle them | §9.1–9.2 |
| Escape hatch | If batchers stop, users withdraw their share in kind straight from the contract | §9.3 |
| Price safety | Two price sources (DEX + oracle), with an automatic pause when they disagree or go stale | §5.4 |
| Staking | Vault ADA delegated to independent pools | §5.5 |
| Tests | Aiken unit tests and property-based tests, including adversarial cases | §10 |

Later: milestone escrow and the ISPO option for Go Public (§8).

## Milestones

| # | Milestone | Status |
|---|---|---|
| 1 | ADA-only vault, share token, request-and-batch, cancel/escape hatch, ADASKET approval, tests | Done (32 tests passing; since v0.11 ADASKET signs and stake pool operators approve) |
| 2 | Basket assets in the vault: in-kind deposits and redemptions, approved-token list with a 7-day delay, service fee (0.25%/yr, capped at 0.50% in the contract) | Done (56 tests passing) |
| 3 | Price safety: Orcfax + DEX pool prices, automatic pause, rebalancing trades with weight and trading-cost limits | In progress: price checks, pause and rebalancing limits done; Minswap V2 pool adapter, pool depth floor, and Orcfax feed matching checked against Orcfax's published datum (118 tests). Next: read a live Orcfax statement on Preview from the off-chain code, and pick test pools for Preview (see [price-sources.md](price-sources.md)) |
| 4 | Staking: vault ADA delegated to independent pools, rewards counted in the share price | |
| 5 | Off-chain code (Lucid Evolution or MeshJS), batcher bot, Preview testnet deployment | |
| 6 | Independent audit, then mainnet | |

## Ground rules

- Everything is open source.
- No mainnet ADA or tokens go in before an independent audit is published.
