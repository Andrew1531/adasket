//// ADASKET · The Cardano Market · https://adasket.net
//// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
//// SPDX-License-Identifier: Apache-2.0
////
//// Price safety (whitepaper section 9.2): every basket token is priced by two independent
//// sources that must agree.
////
//// 1. The Orcfax oracle. Following docs.orcfax.io/consume: the Fact Statement Pointer (FSP)
////    UTxO, marked by the FSP NFT, holds the current Fact Statement (FS) script hash in its
////    datum. Real statements sit in reference inputs holding an FS token of that policy
////    (empty token name), with a datum of
////    { statement: { feed_id, created_at, body: { num, denom } }, context }.
////    Feed IDs are matched by prefix ("CER/MIN-ADA/" matches "CER/MIN-ADA/3"), as Orcfax
////    asks, and when several statements for one feed are shown, the newest one counts, so
////    nobody can pick an older price that suits them.
//// 2. A DEX pool of the token against ADA. Each pool kind has its own adapter:
////    - `ValuePool`: the pool NFT is unique and the price is the pool's ADA over its token.
////    - `MinswapV2`: every pool shares one NFT, so the pool is found by the pair in its
////      datum, and the reserves come from the datum (minswap-dex-v2 `PoolDatum`).
////    A pool with less ADA than the source's `min_pool_lovelace` doesn't count.
////
//// All prices are kept as fractions, in lovelace per smallest unit of the token, so no
//// rounding happens until the very end.

use adasket/types.{
  Asset, MinswapV2, PoolKind, PriceSource, Risk, Settings, ValuePool, bps,
  fsp_token_name,
}
use aiken/cbor
use aiken/collection/list
use aiken/primitive/bytearray
use cardano/address.{Inline, Script}
use cardano/assets.{PolicyId}
use cardano/transaction.{InlineDatum, Input, NoDatum, Output, OutputReference}

/// A price as a fraction: `num / den` lovelace per smallest unit of a token.
pub type Price {
  num: Int,
  den: Int,
}

/// Orcfax's price body (a fraction).
pub type Rational {
  num: Int,
  denom: Int,
}

pub type OrcfaxStatement {
  feed_id: ByteArray,
  created_at: Int,
  body: Rational,
}

pub type OrcfaxDatum {
  statement: OrcfaxStatement,
  context: Data,
}

/// Minswap V2's pool datum, field for field as in minswap-dex-v2
/// (lib/amm_dex_v2/types.ak, `PoolDatum`). Only the pair and the reserves are used.
pub type MinswapV2Pool {
  /// Stake credential of Minswap's pool batching validator.
  pool_batching_stake_credential: Data,
  asset_a: Asset,
  asset_b: Asset,
  total_liquidity: Int,
  /// Asset A's balance that belongs to liquidity providers (the real reserve).
  reserve_a: Int,
  /// Asset B's balance that belongs to liquidity providers (the real reserve).
  reserve_b: Int,
  base_fee_a_numerator: Int,
  base_fee_b_numerator: Int,
  fee_sharing_numerator_opt: Option<Int>,
  allow_dynamic_fee: Bool,
}

/// What the two sources say about one token.
pub type Reading {
  /// Both fresh and within the allowed gap: safe to use, at the oracle price.
  Agree(Price)
  /// Both fresh but too far apart: grounds for a pause.
  Disagree
  /// A source is missing or the oracle price is too old.
  Unknown
}

/// ADA, as DEX datums name it (empty policy and name).
const ada: Asset = Asset { policy_id: "", asset_name: "" }

/// The newest real Orcfax statement whose feed ID starts with `feed_id`.
pub fn oracle_statement(
  refs: List<Input>,
  fsp_policy: PolicyId,
  feed_id: ByteArray,
) -> Option<OrcfaxStatement> {
  when
    list.find(
      refs,
      fn(i) {
        assets.quantity_of(i.output.value, fsp_policy, fsp_token_name) == 1
      },
    )
  is {
    None -> None
    Some(fsp) -> {
      expect InlineDatum(raw) = fsp.output.datum
      expect fs_hash: ByteArray = raw
      list.foldl(
        refs,
        None,
        fn(i, best) {
          if assets.quantity_of(i.output.value, fs_hash, "") >= 1 {
            expect InlineDatum(d) = i.output.datum
            expect fact: OrcfaxDatum = d
            let s = fact.statement
            if bytearray.starts_with(s.feed_id, feed_id) {
              when best is {
                Some(b) ->
                  if s.created_at > b.created_at {
                    Some(s)
                  } else {
                    best
                  }
                None -> Some(s)
              }
            } else {
              best
            }
          } else {
            best
          }
        },
      )
    }
  }
}

/// The Orcfax price of `feed_id`, in lovelace per smallest unit, and when it was made.
pub fn oracle_price(
  refs: List<Input>,
  fsp_policy: PolicyId,
  feed_id: ByteArray,
  decimals: Int,
) -> Option<(Price, Int)> {
  when oracle_statement(refs, fsp_policy, feed_id) is {
    None -> None
    Some(s) ->
      if s.body.num > 0 && s.body.denom > 0 {
        // 1 whole token = num / denom ADA
        //   => num * 1,000,000 / (denom * 10^decimals) lovelace per smallest unit.
        Some(
          (
            Price {
              num: s.body.num * 1_000_000,
              den: s.body.denom * pow10(decimals),
            },
            s.created_at,
          ),
        )
      } else {
        None
      }
  }
}

/// The DEX pool price: the pool's ADA reserve over its token reserve, read the way the
/// source's pool kind keeps them.
pub fn pool_price(refs: List<Input>, src: PriceSource) -> Option<Price> {
  when src.pool_kind is {
    ValuePool -> value_pool_price(refs, src)
    MinswapV2 -> minswap_v2_price(refs, src)
  }
}

/// A pool whose NFT is its own and whose reserves are what it holds.
fn value_pool_price(refs: List<Input>, src: PriceSource) -> Option<Price> {
  when list.find(refs, fn(i) { holds_pool_nft(i, src) }) is {
    None -> None
    Some(pool) ->
      from_reserves(
        assets.lovelace_of(pool.output.value),
        assets.quantity_of(
          pool.output.value,
          src.asset.policy_id,
          src.asset.asset_name,
        ),
        src.min_pool_lovelace,
      )
  }
}

/// A Minswap V2 pool: among the reference inputs holding Minswap's pool NFT, the one
/// whose datum names ADA and this token (in either order). Minswap allows one pool per
/// pair, so anything other than exactly one match gives no price.
fn minswap_v2_price(refs: List<Input>, src: PriceSource) -> Option<Price> {
  let matches =
    list.filter_map(
      refs,
      fn(i) {
        if holds_pool_nft(i, src) {
          expect InlineDatum(raw) = i.output.datum
          expect d: MinswapV2Pool = raw
          if d.asset_a == ada && d.asset_b == src.asset {
            Some((d.reserve_a, d.reserve_b))
          } else if d.asset_b == ada && d.asset_a == src.asset {
            Some((d.reserve_b, d.reserve_a))
          } else {
            None
          }
        } else {
          None
        }
      },
    )
  when matches is {
    [(lovelace, reserve)] -> from_reserves(lovelace, reserve, src.min_pool_lovelace)
    _ -> None
  }
}

fn holds_pool_nft(i: Input, src: PriceSource) -> Bool {
  assets.quantity_of(i.output.value, src.pool.policy_id, src.pool.asset_name) == 1
}

/// ADA reserve over token reserve, if the pool is deep enough.
fn from_reserves(lovelace: Int, reserve: Int, min_lovelace: Int) -> Option<Price> {
  if lovelace > 0 && reserve > 0 && lovelace >= min_lovelace {
    Some(Price { num: lovelace, den: reserve })
  } else {
    None
  }
}

/// True when two prices are within `max_bps` of each other (measured against the lower).
pub fn agree(a: Price, b: Price, max_bps: Int) -> Bool {
  let x = a.num * b.den
  let y = b.num * a.den
  let low = if x < y {
    x
  } else {
    y
  }
  let gap = if x < y {
    y - x
  } else {
    x - y
  }
  gap * bps <= max_bps * low
}

/// True when an oracle price made at `created_at` is no older than `max_age` at any
/// moment the transaction could be valid (up to `latest`), and not from the future.
pub fn fresh(created_at: Int, latest: Int, max_age: Int) -> Bool {
  created_at <= latest && latest - created_at <= max_age
}

/// Read both sources for one token.
pub fn read(
  refs: List<Input>,
  s: Settings,
  src: PriceSource,
  latest: Int,
) -> Reading {
  when
    (
      oracle_price(refs, s.oracle, src.feed_id, src.decimals),
      pool_price(refs, src),
    )
  is {
    (Some((p, made)), Some(q)) ->
      if !fresh(made, latest, s.risk.max_price_age) {
        Unknown
      } else if agree(p, q, s.risk.max_deviation_bps) {
        Agree(p)
      } else {
        Disagree
      }
    _ -> Unknown
  }
}

/// The price source for a token, if the settings have one.
pub fn source_for(s: Settings, a: Asset) -> Option<PriceSource> {
  list.find(s.prices, fn(p) { p.asset == a })
}

/// Safety limits within their hard caps.
pub fn valid_risk(r: Risk) -> Bool {
  and {
    r.max_deviation_bps > 0,
    r.max_deviation_bps <= types.max_deviation_cap,
    r.max_price_age > 0,
    r.max_price_age <= types.max_price_age_cap,
    r.max_weight_bps > 0,
    r.max_weight_bps <= bps,
    r.max_value_loss_bps >= 0,
    r.max_value_loss_bps <= types.max_value_loss_cap,
    r.pause_period >= types.min_pause_period,
    r.pause_period <= types.max_pause_period,
  }
}

/// A price source that can be trusted to mean what it says: a feed ID prefix that ends
/// in "/", sensible decimals, and a pool at least as deep as the hard floor.
pub fn valid_source(src: PriceSource) -> Bool {
  let n = bytearray.length(src.feed_id)
  and {
    n > 1,
    bytearray.at(src.feed_id, n - 1) == 47,
    src.decimals >= 0,
    src.decimals <= types.max_decimals,
    src.min_pool_lovelace >= types.min_pool_lovelace_floor,
  }
}

pub fn pow10(n: Int) -> Int {
  if n <= 0 {
    1
  } else {
    10 * pow10(n - 1)
  }
}

// ---------------------------------------------------------------------------
// Tests

test agree_within_two_percent() {
  // 0.0200 vs 0.0203 lovelace per unit: 1.5% apart.
  agree(Price { num: 200, den: 10_000 }, Price { num: 203, den: 10_000 }, 200)
}

test disagree_beyond_two_percent() {
  !agree(Price { num: 200, den: 10_000 }, Price { num: 205, den: 10_000 }, 200)
}

test agree_is_symmetric() {
  let a = Price { num: 200, den: 10_000 }
  let b = Price { num: 204, den: 10_000 }
  agree(a, b, 200) == agree(b, a, 200)
}

test stale_or_future_prices_are_not_fresh() {
  and {
    fresh(1_000, 4_000, 3_000),
    !fresh(1_000, 4_001, 3_000),
    !fresh(5_000, 4_000, 3_000),
  }
}

// Orcfax: live datum format, feed IDs and the newest statement -----------------------

const t_fsp: PolicyId =
  #"0000000000000000000000000000000000000000000000000000f5b0"

const t_fs: PolicyId =
  #"0000000000000000000000000000000000000000000000000000f5c0"

const t_min: PolicyId =
  #"29d222ce763455e3d7a09a665ce554f00ac89d2e99a1a83d267170c6"

/// Minswap's pool authentication policy (the "MSP" NFT).
const t_msp: PolicyId =
  #"d6aae2059baee188f74917493cf7637e679cd219bdfbbf4dcbeb1d0b"

fn t_input(n: Int, o: Output) -> Input {
  Input {
    output_reference: OutputReference { transaction_id: #"f0", output_index: n },
    output: o,
  }
}

fn t_fsp_input() -> Input {
  t_input(
    0,
    Output {
      address: address.from_script(t_fsp),
      value: assets.from_lovelace(2_000_000)
        |> assets.add(t_fsp, fsp_token_name, 1),
      datum: InlineDatum(t_fs),
      reference_script: None,
    },
  )
}

fn t_fact(n: Int, policy: PolicyId, feed_id: ByteArray, num: Int, at: Int) -> Input {
  t_input(
    n,
    Output {
      address: address.from_script(policy),
      value: assets.from_lovelace(2_000_000) |> assets.add(policy, "", 1),
      datum: InlineDatum(
        OrcfaxDatum {
          statement: OrcfaxStatement {
            feed_id,
            created_at: at,
            body: Rational { num, denom: 100 },
          },
          context: Void,
        },
      ),
      reference_script: None,
    },
  )
}

/// A real Orcfax statement datum, as published (docs.orcfax.io/consume, "Example
/// datum"): feed "CER/CBLP-ADA/3", made at 1769374523749, 1 CBLP = 54301 / 1250000000 ADA,
/// with Orcfax's own context. Our types must read it exactly as it is on chain.
const live_orcfax_datum: ByteArray =
  #"d8799fd8799f4e4345522f43424c502d4144412f331b0000019bf6f0a165d8799f19d41d1a4a817c80ffffd8799f581c3c12f6735ef87655c5b27bced3f828d857d0a27fd20f2cda18ebf2fbffff"

test live_orcfax_datum_parses() {
  expect Some(raw) = cbor.deserialise(live_orcfax_datum)
  expect fact: OrcfaxDatum = raw
  and {
    fact.statement.feed_id == "CER/CBLP-ADA/3",
    bytearray.starts_with(fact.statement.feed_id, "CER/CBLP-ADA/"),
    fact.statement.created_at == 1_769_374_523_749,
    fact.statement.body == Rational { num: 54_301, denom: 1_250_000_000 },
  }
}

test live_orcfax_datum_gives_the_right_price() {
  expect Some(raw) = cbor.deserialise(live_orcfax_datum)
  let fact =
    t_input(
      1,
      Output {
        address: address.from_script(t_fs),
        value: assets.from_lovelace(2_000_000) |> assets.add(t_fs, "", 1),
        datum: InlineDatum(raw),
        reference_script: None,
      },
    )
  // CBLP has 6 decimals: 54301 * 1e6 / (1.25e9 * 1e6) lovelace per smallest unit.
  oracle_price([t_fsp_input(), fact], t_fsp, "CER/CBLP-ADA/", 6) == Some(
    (Price { num: 54_301_000_000, den: 1_250_000_000_000_000 }, 1_769_374_523_749),
  )
}

test versioned_feed_id_matches_its_prefix() {
  oracle_price(
    [t_fsp_input(), t_fact(1, t_fs, "CER/MIN-ADA/3", 2, 5)],
    t_fsp,
    "CER/MIN-ADA/",
    0,
  ) == Some((Price { num: 2_000_000, den: 100 }, 5))
}

test longer_feed_name_does_not_match() {
  oracle_price(
    [t_fsp_input(), t_fact(1, t_fs, "CER/MIN-ADAX/3", 2, 5)],
    t_fsp,
    "CER/MIN-ADA/",
    0,
  ) == None
}

test newest_statement_counts() {
  // An older, cheaper statement can't be picked over the newest one, in either order.
  let old = t_fact(1, t_fs, "CER/MIN-ADA/3", 2, 5)
  let new = t_fact(2, t_fs, "CER/MIN-ADA/3", 3, 9)
  let want = Some((Price { num: 3_000_000, den: 100 }, 9))
  and {
    oracle_price([t_fsp_input(), old, new], t_fsp, "CER/MIN-ADA/", 0) == want,
    oracle_price([t_fsp_input(), new, old], t_fsp, "CER/MIN-ADA/", 0) == want,
  }
}

test statement_without_fs_token_is_ignored() {
  // Anyone can put a datum at Orcfax's address; only the FS token makes it real.
  oracle_price(
    [t_fsp_input(), t_fact(1, t_min, "CER/MIN-ADA/3", 2, 5)],
    t_fsp,
    "CER/MIN-ADA/",
    0,
  ) == None
}

test no_pointer_no_price() {
  oracle_price([t_fact(1, t_fs, "CER/MIN-ADA/3", 2, 5)], t_fsp, "CER/MIN-ADA/", 0) == None
}

// Pool adapters -----------------------------------------------------------------------

fn t_source(kind: PoolKind) -> PriceSource {
  PriceSource {
    asset: Asset { policy_id: t_min, asset_name: "MIN" },
    feed_id: "CER/MIN-ADA/",
    decimals: 6,
    pool: when kind is {
      MinswapV2 -> Asset { policy_id: t_msp, asset_name: #"4d5350" }
      ValuePool -> Asset { policy_id: t_msp, asset_name: "MINPOOL" }
    },
    pool_kind: kind,
    min_pool_lovelace: 1_000_000_000,
  }
}

/// Minswap V2's datum exactly as minswap-dex-v2 defines it, with its real stake
/// credential type, so the test builds the bytes a real pool carries.
type RealMinswapV2Datum {
  pool_batching_stake_credential: address.StakeCredential,
  asset_a: Asset,
  asset_b: Asset,
  total_liquidity: Int,
  reserve_a: Int,
  reserve_b: Int,
  base_fee_a_numerator: Int,
  base_fee_b_numerator: Int,
  fee_sharing_numerator_opt: Option<Int>,
  allow_dynamic_fee: Bool,
}

/// A Minswap V2 pool of `a` against `b`, with reserves `ra` and `rb`. Its UTxO also
/// holds 4.5 ADA locked and 500 ADA of Minswap's fee share that aren't reserves.
fn t_minswap(n: Int, a: Asset, b: Asset, ra: Int, rb: Int) -> Input {
  let value =
    assets.from_lovelace(4_500_000 + 500_000_000)
      |> assets.add(t_msp, #"4d5350", 1)
      |> assets.add(a.policy_id, a.asset_name, ra)
      |> assets.add(b.policy_id, b.asset_name, rb)
  t_input(
    n,
    Output {
      address: address.from_script(
        #"d6ba9b7509eac866288ff5072d2a18205ac56f744bc82dcd808cb8fe",
      ),
      value,
      datum: InlineDatum(
        RealMinswapV2Datum {
          pool_batching_stake_credential: Inline(
            Script(#"fb39ea6bb975ea6de4a2c51572234dc584c89beccc09a49934389e51"),
          ),
          asset_a: a,
          asset_b: b,
          total_liquidity: 1_000_000,
          reserve_a: ra,
          reserve_b: rb,
          base_fee_a_numerator: 30,
          base_fee_b_numerator: 30,
          fee_sharing_numerator_opt: Some(1_666),
          allow_dynamic_fee: False,
        },
      ),
      reference_script: None,
    },
  )
}

const t_min_asset: Asset = Asset { policy_id: t_min, asset_name: "MIN" }

const t_other: Asset =
  Asset {
    policy_id: #"0000000000000000000000000000000000000000000000000000cafe",
    asset_name: "SNEK",
  }

test minswap_v2_price_comes_from_the_datum() {
  // 2,000 ADA against 100,000 MIN: 0.02 lovelace per smallest unit. The 504.5 ADA in
  // the UTxO that isn't a reserve must not count.
  pool_price(
    [t_minswap(3, ada, t_min_asset, 2_000_000_000, 100_000_000_000)],
    t_source(MinswapV2),
  ) == Some(Price { num: 2_000_000_000, den: 100_000_000_000 })
}

test minswap_v2_finds_its_pair_among_other_pools() {
  // Every Minswap pool holds the same NFT; another pair's pool must be skipped.
  pool_price(
    [
      t_minswap(2, ada, t_other, 9_000_000_000, 1_000),
      t_minswap(3, ada, t_min_asset, 2_000_000_000, 100_000_000_000),
    ],
    t_source(MinswapV2),
  ) == Some(Price { num: 2_000_000_000, den: 100_000_000_000 })
}

test minswap_v2_token_first_pair_ok() {
  pool_price(
    [t_minswap(3, t_min_asset, ada, 100_000_000_000, 2_000_000_000)],
    t_source(MinswapV2),
  ) == Some(Price { num: 2_000_000_000, den: 100_000_000_000 })
}

test minswap_v2_other_pair_only_gives_no_price() {
  pool_price(
    [t_minswap(2, ada, t_other, 9_000_000_000, 1_000)],
    t_source(MinswapV2),
  ) == None
}

test minswap_v2_token_to_token_pool_gives_no_price() {
  pool_price(
    [t_minswap(2, t_other, t_min_asset, 9_000_000_000, 1_000)],
    t_source(MinswapV2),
  ) == None
}

test minswap_v2_thin_pool_gives_no_price() {
  // 999 ADA is below the source's 1,000 ADA minimum.
  pool_price(
    [t_minswap(3, ada, t_min_asset, 999_000_000, 50_000_000_000)],
    t_source(MinswapV2),
  ) == None
}

test minswap_v2_pool_without_the_nft_is_ignored() {
  let fake =
    t_input(
      4,
      Output {
        address: address.from_script(t_msp),
        value: assets.from_lovelace(2_000_000_000)
          |> assets.add(t_min, "MIN", 1),
        datum: InlineDatum(
          RealMinswapV2Datum {
            pool_batching_stake_credential: Inline(Script(#"00")),
            asset_a: ada,
            asset_b: t_min_asset,
            total_liquidity: 1,
            reserve_a: 2_000_000_000,
            reserve_b: 1,
            base_fee_a_numerator: 30,
            base_fee_b_numerator: 30,
            fee_sharing_numerator_opt: None,
            allow_dynamic_fee: False,
          },
        ),
        reference_script: None,
      },
    )
  pool_price([fake], t_source(MinswapV2)) == None
}

test value_pool_thin_pool_gives_no_price() {
  let thin =
    t_input(
      5,
      Output {
        address: address.from_script(#"00"),
        value: assets.from_lovelace(999_000_000)
          |> assets.add(t_min, "MIN", 50_000_000_000)
          |> assets.add(t_msp, "MINPOOL", 1),
        datum: NoDatum,
        reference_script: None,
      },
    )
  pool_price([thin], t_source(ValuePool)) == None
}

// Price source settings --------------------------------------------------------------

test valid_source_ok() {
  valid_source(t_source(MinswapV2))
}

test feed_id_must_end_with_a_slash() {
  !valid_source(PriceSource { ..t_source(MinswapV2), feed_id: "CER/MIN-ADA" })
}

test pool_minimum_has_a_hard_floor() {
  !valid_source(
    PriceSource { ..t_source(MinswapV2), min_pool_lovelace: 999_999_999 },
  )
}

test decimals_must_be_sensible() {
  and {
    !valid_source(PriceSource { ..t_source(MinswapV2), decimals: -1 }),
    !valid_source(PriceSource { ..t_source(MinswapV2), decimals: 20 }),
  }
}
