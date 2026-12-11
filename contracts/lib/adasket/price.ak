//// ADASKET · The Cardano Market · https://adasket.net
//// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
//// SPDX-License-Identifier: Apache-2.0
////
//// Price safety (whitepaper section 9.2): every basket token is priced by two independent
//// sources that must agree.
////
//// 1. The Orcfax oracle. Following docs.orcfax.io/consume: the Fact Statement Pointer (FSP)
////    UTxO, marked by the FSP NFT, holds the current Fact Statement (FS) script hash in its
////    datum. Real statements sit in reference inputs holding an FS token of that policy,
////    with a datum of { statement: { feed_id, created_at, body: { num, denom } }, context }.
//// 2. A DEX pool of the token against ADA, marked by its pool NFT: the price is the pool's
////    ADA divided by its token reserve. (Pools that keep reserves in their datum need an
////    adapter per DEX before mainnet.)
////
//// All prices are kept as fractions, in lovelace per smallest unit of the token, so no
//// rounding happens until the very end.

use adasket/types.{Asset, PriceSource, Risk, Settings, bps, fsp_token_name}
use aiken/collection/list
use cardano/assets.{PolicyId}
use cardano/transaction.{InlineDatum, Input}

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

/// What the two sources say about one token.
pub type Reading {
  /// Both fresh and within the allowed gap: safe to use, at the oracle price.
  Agree(Price)
  /// Both fresh but too far apart: grounds for a pause.
  Disagree
  /// A source is missing or the oracle price is too old.
  Unknown
}

/// The Orcfax price of `feed_id`, in lovelace per smallest unit, and when it was made.
pub fn oracle_price(
  refs: List<Input>,
  fsp_policy: PolicyId,
  feed_id: ByteArray,
  decimals: Int,
) -> Option<(Price, Int)> {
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
      let statements = list.filter_map(
        refs,
        fn(i) {
          if assets.quantity_of(i.output.value, fs_hash, "") >= 1 {
            expect InlineDatum(d) = i.output.datum
            expect fact: OrcfaxDatum = d
            Some(fact.statement)
          } else {
            None
          }
        },
      )
      when list.find(statements, fn(s) { s.feed_id == feed_id }) is {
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
  }
}

/// The DEX pool price: the pool's ADA over its token reserve.
pub fn pool_price(refs: List<Input>, src: PriceSource) -> Option<Price> {
  when
    list.find(
      refs,
      fn(i) {
        assets.quantity_of(
          i.output.value,
          src.pool.policy_id,
          src.pool.asset_name,
        ) == 1
      },
    )
  is {
    None -> None
    Some(pool) -> {
      let lovelace = assets.lovelace_of(pool.output.value)
      let reserve = assets.quantity_of(
        pool.output.value,
        src.asset.policy_id,
        src.asset.asset_name,
      )
      if lovelace > 0 && reserve > 0 {
        Some(Price { num: lovelace, den: reserve })
      } else {
        None
      }
    }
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
