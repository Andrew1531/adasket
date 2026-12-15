# Price sources: Orcfax and DEX pools

Notes for the Milestone 3 price checks (whitepaper §5.4). Checked on 15 Dec 2026 against Orcfax's docs and feed list and Minswap's contracts and SDK.

## Orcfax

- **Preview deployment (v1):** Fact Statement Pointer (FSP) policy `0690081bc113f74e04640ea78a87d88abbd2f18831c44c4064524230`; current Fact Statement (FS) script `e6c8a314ae942401619460f00c69de3d1b996db588d4042243a4b259`. The vault settings hold the FSP policy (`oracle`), never the FS hash, so an Orcfax upgrade doesn't break the vault.
- **Mainnet (v1):** FSP `8793893b5dda6a513ba63c80e9d7b2d4f108060c11979bfc7d863ff0`.
- **Preprod:** Orcfax lists an active FSP (`f4c6dcd7cf4ad371db15e2883811d489c4bd82c55a0d16ea73688e2e`, since Aug 2025) but publishes no Preprod feed list.
- **Datum:** `{ statement: { feed_id, created_at, body: { num, denom } }, context }`, all inline. The FS token has an empty name. `context` is Orcfax's own and is read as plain data.
- **Feed IDs:** Orcfax may add a version (`CER/MIN-ADA/3`), so contracts must match a prefix ending in `/` (`CER/MIN-ADA/`). The contract now does this and refuses a feed setting without the closing slash.
- **Direction:** `X-ADA` feeds are the price of 1 X in ADA, which is what the vault expects. `ADA-X` feeds (such as `ADA-DJED`, `ADA-iUSD`) are the other way round and can't be used as a source yet.
- **Preview feeds** include `MIN-ADA`, `SNEK-ADA`, `INDY-ADA`, `IAG-ADA`, `LQ-ADA`, `SUNDAE-ADA`, `HOSKY-ADA`, `WMTX-ADA`, `NIGHT-ADA` and more, mostly hourly with a 2% deviation trigger. They are "showcase" feeds: Orcfax may change or drop them without notice, and they carry **mainnet** prices.

## Minswap V2

- **Pool datum** (`minswap-dex-v2`, `lib/amm_dex_v2/types.ak`, `PoolDatum`): stake credential, `asset_a`, `asset_b`, `total_liquidity`, `reserve_a`, `reserve_b`, two fee numerators, an optional fee-sharing numerator, and `allow_dynamic_fee`. The contract reads this layout as `price.MinswapV2Pool`.
- **Pool NFT:** every pool holds the same token, `MSP` (`4d5350`) under the authen policy, so the pair must be read from the datum. Minswap allows one pool per pair.
- **Reserves:** the datum reserves are the real ones. The UTxO also holds 4.5 ADA locked at creation and any fee share, so the UTxO's ADA overstates the reserve.
- **Testnet authen policy:** `d6aae2059baee188f74917493cf7637e679cd219bdfbbf4dcbeb1d0b` (pool NFT `d6aae2…0b.4d5350`), pool script `d6ba9b7509eac866288ff5072d2a18205ac56f744bc82dcd808cb8fe`. **Mainnet authen policy:** `f5808c2c990d86da54bfc97d89cee6efa20cd8461616359478d96b4c`.
- **Networks:** Minswap V2 is deployed on **Preprod and mainnet only**, not Preview.

## What this means for the Preview testnet

Orcfax's Preview feeds follow mainnet prices, while tokens and pools on Preview are test copies. So on Preview the two sources only agree if ADASKET seeds its own test pools at the ratio the Orcfax feed shows. Options:

1. **Stay on Preview** (current plan): use `ValuePool` test pools that ADASKET creates for each test token, seeded at the Orcfax price, and prove the Minswap V2 adapter with unit tests until mainnet.
2. **Move to Preprod:** Minswap V2 is live there, but Orcfax publishes no Preprod feed list, so feeds would need confirming with Orcfax first.

## Pause griefing

Anyone may pause by showing prices that disagree, so a cheap way to move a pool's price would let someone stop deposits and rebalancing (never withdrawals). Two guards are in the contract: the newest Orcfax statement always counts, and each source sets a minimum pool depth (`min_pool_lovelace`, hard floor 1,000 ADA). For mainnet the depth should be set far higher than the floor.
