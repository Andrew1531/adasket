# ADASKET contracts

Aiken smart contracts for the Top 5 Index (whitepaper §5 and §9). **Testnet only: not audited, holds no mainnet ADA or tokens.**

## Who controls what

- **ADASKET approves every change to a basket.** Creating a vault, every deposit and any change to ADASKET's own signing keys need `threshold` of ADASKET's `admins` keys (a company multisig, for example 2 of 3) to sign. Nothing in a basket moves without it.
- **Settings changes wait 7 days.** The approved-token list, the service fee and the treasury address can only change through a proposal signed by ADASKET, and the contract lets anyone apply it only after 7 days, so holders can leave first. ADASKET can cancel a proposal.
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
| `Rebalance` | ADASKET only. Every token held before or after needs two fresh, agreeing prices. The vault may lose at most `max_value_loss_bps` to trading costs, and no token may end above `max_weight_bps` unless its weight went down. |
| `Pause` / `Resume` | Anyone can pause by showing two fresh prices that disagree; ADASKET can pause any time and resume early. A pause stops deposits and rebalancing for `pause_period`. **Withdrawals are never paused.** |
| Hard caps | The price gap may never be set above 10%, the price age above 1 day, the trading cost above 2%, or the pause outside 1 hour to 7 days. Price sources and limits are settings, so they change only after the 7-day delay. |

## Not built yet

A pool adapter for each DEX (some, such as Minswap V2, keep reserves in the pool datum), staking delegation, and the off-chain code. See [docs/contracts-plan.md](../docs/contracts-plan.md).

## Build and test

```sh
aiken check   # 78 tests
aiken build   # writes plutus.json
```
