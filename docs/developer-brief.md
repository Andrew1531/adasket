# Wanted: Cardano smart-contract developer (Aiken)

ADASKET is looking for a Cardano smart-contract developer to build its first audited product, as a contractor or as a technical co-founder.

## What ADASKET is

ADASKET, The Cardano Market, is a non-custodial platform on Cardano mainnet:

1. **Top 5 Index:** one token backed by Cardano's top working platforms, plus staked ADA.
2. **Builder Scoreboard:** every project that applies for community funding, ranked on what it ships. Price never counts.
3. **Go Public (later):** the community funds builders directly through milestone escrow.

The [whitepaper](../WHITEPAPER.md) (draft v0.5) covers the design. Website and app screens, the open-data indexer, and the plan are done. **The contracts are next, and that's where you come in.**

## What you'd build first (Testnet MVP on Preprod)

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

## You probably have

- Shipped Aiken (or Plutus) validators to Cardano mainnet
- A solid grasp of eUTXO concurrency: batching, sharding, avoiding contention
- Experience with Lucid Evolution or MeshJS for off-chain code
- Comfort working in the open: public repo, written specs, and an external audit at the end

**Nice to have:** DEX or oracle integrations (Charli3, Orcfax), Ogmios/Kupo, a past Catalyst delivery record.

## How we work

- Paid by **milestone**, in ADA or stablecoins. Terms are agreed up front, before work starts.
- Everything is open source. No real money goes in before an independent audit is published.
- A co-founder role is open for the right person.

## Get in touch

- Open an issue in this repo titled **"Developer: your name"** with links to your past work, or
- DM [@adasket_](https://x.com/adasket_) on X.
