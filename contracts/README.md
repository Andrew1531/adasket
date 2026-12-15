# ADASKET contracts

Aiken smart contracts for the Top 5 Index (whitepaper §5 and §9). **Testnet only: not audited, holds no mainnet ADA or tokens.**

## Who controls what

- **ADASKET is the only signer.** One ADASKET key (`signer`) signs every admin action. Nothing in a basket moves without it.
- **Stake pool operators approve.** The bigger actions also need `approvals` of the `approvers` keys, held by independent Cardano stake pool operators (for example 2 of 3): creating a vault, proposing a settings change, rebalancing, ending a pause early, and replacing any of these keys. Approvers can't act without ADASKET, and ADASKET can't do these alone. ADASKET's key alone is enough only for deposits, pausing and cancelling a proposal. ADASKET's key can't also be an approver.
- **Settings changes wait 7 days.** The approved-token list, the service fee and the treasury address can only change through a proposal signed by ADASKET and approved by the stake pool operators, and the contract lets anyone apply it only after 7 days, so holders can leave first. ADASKET can cancel a proposal.
- **Holders always own their share.** Withdrawals need no one's approval. Not even ADASKET can take anything out of a vault without burning matching shares, or stop a holder from redeeming.
- **The fee has a hard cap.** ADASKET's service fee is paid by minting new shares to the public treasury, at most the set rate for the time passed. The contract refuses any rate above 0.50% a year. Nothing leaves the vault for the fee.

## Milestone 2: basket tokens, approved-token list and service fee

| Validator | What it does |
|---|---|
| `index` (mint + spend) | The vault and the share token in one script, so the share token's policy ID is the vault's own hash. `Init` creates the vault once from a seed UTxO. `Settle`: shares are minted or burned only while the vault is spent, at a fair price for **every** token held: depositing mints at most `amount added × shares ÷ amount held` for each token (deposits come in the vault's own mix), and redeeming takes at most `shares burned × amount held ÷ shares` of each token (withdrawals are in kind). Rounding always favors the vault. Only ADA and listed tokens can come in; anything else can only leave, so a delisted token can still be withdrawn. `CollectFee`, `ProposeChange`, `ApplyChange` and `CancelChange` handle the fee and the 7-day settings delay. |
| `request` | Deposit and redemption requests. Any batcher can fill one, but only in the same transaction as a vault settlement and only by paying the owner at least `min_out`, plus at least `min_tokens` of each basket token. Each payment is tagged with its request, so one payment can't fill two requests. The owner can cancel at any time. |

**Escape hatch:** withdrawing needs no one's permission. If every batcher stops, a user can burn shares and take their part of the vault directly.

## Milestone 3 (in progress): price safety

| Piece | What it does |
|---|---|
| `lib/adasket/price.ak` | Reads two prices for each token: the **Orcfax** oracle (found through Orcfax's Fact Statement Pointer, so a fake statement is ignored) and a **DEX pool** of the token against ADA. Prices are kept as exact fractions. `read` says whether they are fresh and agree. |
| Orcfax feed IDs | Each price source names a feed prefix ending in `/` (for example `CER/MIN-ADA/`), and statements match by prefix, as Orcfax asks, since it may add a version (`CER/MIN-ADA/3`). When several statements for one feed are shown, only the newest counts, so nobody can pick an older price to trigger a pause. A test reads Orcfax's real published datum bytes with these types. |
| Pool adapters | Each price source says how its pool keeps its reserves. `ValuePool`: the pool NFT is the pool's own, and the price is its ADA over its token. `MinswapV2`: every Minswap V2 pool holds the same `MSP` NFT, so the pool is the one whose datum names ADA and the token, and the reserves come from the datum (the UTxO also holds ADA that isn't a reserve). |
| Pool depth | Each price source sets the least ADA its pool must hold (`min_pool_lovelace`, never below 1,000 ADA). A thinner pool gives no price, so it can't pass a check or be pushed around cheaply to trigger a pause. |
| `Rebalance` | ADASKET signs and the stake pool approvers approve. Every token held before or after needs two fresh, agreeing prices. The vault may lose at most `max_value_loss_bps` to trading costs, and no token may end above `max_weight_bps` unless its weight went down. |
| `Pause` / `Resume` | Anyone can pause by showing two fresh prices that disagree; ADASKET can pause any time; ending a pause early also needs the stake pool approvals. A pause stops deposits and rebalancing for `pause_period`. **Withdrawals are never paused.** |
| Hard caps | The price gap may never be set above 10%, the price age above 1 day, the trading cost above 2%, or the pause outside 1 hour to 7 days. Price sources and limits are settings, so they change only after the 7-day delay. |

## Not built yet

Adapters for DEXes other than Minswap V2, staking delegation, and the off-chain code. Minswap V2 isn't deployed on Preview (only Preprod and mainnet); see [docs/price-sources.md](../docs/price-sources.md). See [docs/contracts-plan.md](../docs/contracts-plan.md).

## Build and test

```sh
aiken check   # 118 tests
aiken build   # writes plutus.json
```
