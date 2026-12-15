//// ADASKET · The Cardano Market · https://adasket.net
//// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
//// SPDX-License-Identifier: Apache-2.0
////
//// Index vault and share token, one script: the share token's policy ID is the vault's
//// script hash, so shares can only exist against this vault.
////
//// Milestone 3: the vault holds ADA and the basket tokens on its approved-token list,
//// charges ADASKET's service fee, and checks two price sources (Orcfax + a DEX pool)
//// before it trades. If the sources disagree, anyone can pause deposits and rebalancing;
//// withdrawals are never paused. Staking comes next.
////
//// Who controls what:
//// - ADASKET is the only signer. Its one key (`signer`) signs every admin action, and
////   that key alone can: let deposits in, pause, and cancel a pending change.
//// - Stake pool operators approve. The bigger actions also need `approvals` of the
////   `approvers` keys (independent Cardano stake pool operators, for example 2 of 3):
////   creating the vault, proposing a settings change (approved-token list, fee,
////   treasury), rebalancing, resuming after a pause, and changing any of these keys.
////   Approvers can never act without ADASKET, and ADASKET can never do these alone.
////   Proposals still wait 7 days before anyone can apply them, so holders can leave first.
//// - Withdrawals never need ADASKET: a holder can always burn shares and take their
////   fair part of every token in the vault. ADASKET can never take anyone's share.
//// - The fee is paid by minting new shares to the public treasury, at most fee_bps per
////   year for the time passed, and never above 0.50% a year. Nothing leaves the vault.
////
//// Rules:
//// - Init: spending a seed UTxO creates the vault NFT once, in a vault with 0 shares.
//// - Shares are minted or burned only in a transaction that spends the vault.
//// - Depositing: for every holding, shares minted <= amount added x shares / amount held
////   (deposits come in the same mix as the vault, and round for the vault).
//// - Redeeming: for every holding, amount taken <= shares burned x amount held / shares.
//// - Only ADA and tokens on the approved-token list can come in; anything else can only
////   leave (so a token removed from the list can still be withdrawn).
//// - Rebalance (ADASKET + pool approvals): every token the vault holds before or after must have two
////   fresh prices that agree. The vault may not lose more than the allowed trading cost,
////   and no token may end above its weight limit unless its weight went down.
//// - Pause: anyone can pause by showing two fresh prices that disagree; ADASKET can pause
////   at any time; resuming needs ADASKET + pool approvals. A pause stops deposits and rebalancing, never withdrawals.

use adasket/price.{Agree, Disagree, Price}
use adasket/types.{
  ApplyChange, CancelChange, CollectFee, Init, MinswapV2, MintRedeemer, Pause,
  Pending, ProposeChange, Rebalance, Resume, Risk, Settings, Settle, Shares,
  ValuePool, VaultDatum,
  VaultRedeemer, bps, change_delay, max_basket, max_fee_bps, share_name,
  vault_name, year_ms,
}
use aiken/collection/dict
use aiken/collection/list
use aiken/crypto.{VerificationKeyHash}
use aiken/interval.{Finite, Interval}
use cardano/address.{Address, Script}
use cardano/assets.{AssetName, PolicyId, Value}
use cardano/transaction.{
  InlineDatum, Input, Output, OutputReference, Transaction,
}

validator index(seed: OutputReference) {
  mint(redeemer: MintRedeemer, policy_id: PolicyId, self: Transaction) {
    let minted = assets.tokens(self.mint, policy_id) |> dict.to_pairs
    when redeemer is {
      Init -> {
        expect list.any(self.inputs, fn(i) { i.output_reference == seed })
        expect [Pair(name, 1)] = minted
        expect name == vault_name
        expect [vault] = vault_outputs(self.outputs, policy_id)
        expect vault.address.payment_credential == Script(policy_id)
        expect only_ada_and_nft(vault, policy_id)
        let d = vault_datum(vault)
        expect valid_keys(d)
        expect valid_settings(d.settings, policy_id)
        expect approved(self.extra_signatories, d)
        d.shares == 0 && d.pending == None && d.paused_until == 0
      }
      Shares -> {
        expect [Pair(name, _)] = minted
        expect name == share_name
        list.any(self.inputs, fn(i) { is_vault(i.output, policy_id) })
      }
    }
  }

  spend(
    datum: Option<VaultDatum>,
    redeemer: VaultRedeemer,
    own_ref: OutputReference,
    self: Transaction,
  ) {
    expect Some(d) = datum
    expect Some(own) = transaction.find_input(self.inputs, own_ref)
    expect Script(policy_id) = own.output.address.payment_credential
    // Only the real vault can be spent, and only one at a time.
    expect is_vault(own.output, policy_id)
    expect [_] = list.filter(
      self.inputs,
      fn(i) { is_vault(i.output, policy_id) },
    )
    expect [next] = vault_outputs(self.outputs, policy_id)
    // Same address, so staking stays the same.
    expect next.address == own.output.address
    let nd = vault_datum(next)
    let held = holdings(own.output.value, policy_id)
    let after = holdings(next.value, policy_id)
    let delta = assets.quantity_of(self.mint, policy_id, share_name)
    // ADASKET signed (enough for the protective actions).
    let adasket_signed = list.has(self.extra_signatories, d.signer)
    // ADASKET signed and enough stake pool operators approved (the bigger actions).
    let pools_approved = approved(self.extra_signatories, d)
    when redeemer is {
      Settle -> {
        // Withdrawals never need ADASKET. Deposits need ADASKET's signature.
        expect delta < 0 || adasket_signed
        // Deposits wait while prices are paused. Withdrawals never do.
        expect delta <= 0 || not_paused(self.validity_range, d.paused_until)
        // The signer and approver keys change only with ADASKET + pool approvals,
        // and must stay usable.
        expect
          nd.signer == d.signer && nd.approvers == d.approvers && nd.approvals == d.approvals || pools_approved
        expect valid_keys(nd)
        // Settings, fee clock and proposals can't change here.
        expect
          nd == VaultDatum {
            ..d,
            shares: d.shares + delta,
            signer: nd.signer,
            approvers: nd.approvers,
            approvals: nd.approvals,
          }
        expect nd.shares >= 0
        expect only_listed_come_in(held, after, d.settings)
        fair_settlement(d.shares, held, after, delta)
      }
      CollectFee -> {
        let now = start_time(self.validity_range)
        let elapsed = now - d.fee_paid_until
        expect elapsed > 0 && delta > 0
        expect fee_within_rate(d.shares, d.settings.fee_bps, elapsed, delta)
        expect
          nd == VaultDatum {
            ..d,
            shares: d.shares + delta,
            fee_paid_until: now,
          }
        expect only_ada_added(held, after)
        // Every fee share goes to the public treasury.
        list.any(
          self.outputs,
          fn(o) {
            o.address == d.settings.treasury && assets.quantity_of(
              o.value,
              policy_id,
              share_name,
            ) >= delta
          },
        )
      }
      ProposeChange -> {
        expect pools_approved && delta == 0
        expect Some(Pending { settings, effective_at }) = nd.pending
        expect valid_settings(settings, policy_id)
        expect effective_at >= end_time(self.validity_range) + change_delay
        expect nd == VaultDatum { ..d, pending: nd.pending }
        only_ada_added(held, after)
      }
      ApplyChange -> {
        expect Some(Pending { settings, effective_at }) = d.pending
        expect delta == 0
        let now = start_time(self.validity_range)
        expect now >= effective_at
        // Fee not yet collected at the old rate is dropped, in holders' favor.
        expect
          nd == VaultDatum { ..d, settings, pending: None, fee_paid_until: now }
        only_ada_added(held, after)
      }
      CancelChange -> {
        // Cancelling only protects holders, so ADASKET's signature is enough.
        expect adasket_signed && delta == 0
        expect nd == VaultDatum { ..d, pending: None }
        only_ada_added(held, after)
      }
      Rebalance -> {
        expect pools_approved && delta == 0
        expect not_paused(self.validity_range, d.paused_until)
        expect nd == d
        expect only_listed_come_in(held, after, d.settings)
        let priced = price_all(
          assets.merge(held, after),
          d.settings,
          self.reference_inputs,
          end_time(self.validity_range),
        )
        rebalance_ok(held, after, priced, d.settings.risk)
      }
      Pause -> {
        expect delta == 0
        let latest = end_time(self.validity_range)
        expect
          adasket_signed || list.any(
            d.settings.prices,
            fn(src) {
              when
                price.read(self.reference_inputs, d.settings, src, latest)
              is {
                Disagree -> True
                _ -> False
              }
            },
          )
        let until = latest + d.settings.risk.pause_period
        let next_until = if until > d.paused_until {
          until
        } else {
          d.paused_until
        }
        expect nd == VaultDatum { ..d, paused_until: next_until }
        only_ada_added(held, after)
      }
      Resume -> {
        expect pools_approved && delta == 0
        expect nd == VaultDatum { ..d, paused_until: 0 }
        only_ada_added(held, after)
      }
    }
  }

  else(_) {
    fail
  }
}

/// The share-price rule, for every token the vault holds. Rounding always favors the
/// vault, so no one can drain it with many small transactions.
pub fn fair_settlement(
  shares: Int,
  held: Value,
  after: Value,
  delta: Int,
) -> Bool {
  let change = assets.merge(after, assets.negate(held))
  let nothing_leaves = list.all(
    assets.flatten(change),
    fn(item) {
      let (_, _, q) = item
      q >= 0
    },
  )
  if delta > 0 {
    nothing_leaves && if shares == 0 {
      // First deposit: 1 share per lovelace added.
      delta <= assets.lovelace_of(change)
    } else {
      // Every holding grows at least in proportion to the new shares.
      list.all(
        assets.flatten(held),
        fn(item) {
          let (p, n, q_in) = item
          delta * q_in <= assets.quantity_of(change, p, n) * shares
        },
      )
    }
  } else if delta < 0 {
    let burned = -delta
    list.all(
      assets.flatten(change),
      fn(item) {
        let (p, n, q) = item
        q >= 0 || -q * shares <= burned * assets.quantity_of(held, p, n)
      },
    )
  } else {
    // No shares change: holdings may only grow (staking rewards, donations).
    nothing_leaves
  }
}

/// The service fee: new shares <= shares x rate x time passed (rounds for holders).
pub fn fee_within_rate(
  shares: Int,
  fee_bps: Int,
  elapsed: Int,
  minted: Int,
) -> Bool {
  minted * bps * year_ms <= shares * fee_bps * elapsed
}

/// True when ADASKET signed and at least `approvals` of the stake pool approvers signed.
pub fn approved(signers: List<VerificationKeyHash>, d: VaultDatum) -> Bool {
  list.has(signers, d.signer) && list.count(
    d.approvers,
    fn(a) { list.has(signers, a) },
  ) >= d.approvals
}

/// Usable keys: approvers distinct and separate from ADASKET's key, and an approval
/// count between 1 and the number of approvers.
fn valid_keys(d: VaultDatum) -> Bool {
  and {
    d.approvals >= 1,
    d.approvals <= list.length(d.approvers),
    list.unique(d.approvers) == d.approvers,
    !list.has(d.approvers, d.signer),
  }
}

/// Fee within the hard cap, a short list of distinct outside tokens, a price source for
/// every listed token, and safety limits within their hard caps.
fn valid_settings(s: Settings, own_policy: PolicyId) -> Bool {
  and {
    price.valid_risk(s.risk),
    list.all(s.basket, fn(a) { price.source_for(s, a) != None }),
    list.all(s.prices, price.valid_source),
    list.unique(list.map(s.prices, fn(p) { p.asset })) == list.map(
      s.prices,
      fn(p) { p.asset },
    ),
    s.fee_bps >= 0,
    s.fee_bps <= max_fee_bps,
    list.length(s.basket) <= max_basket,
    list.unique(s.basket) == s.basket,
    list.all(
      s.basket,
      fn(a) { a.policy_id != own_policy && a.policy_id != assets.ada_policy_id },
    ),
  }
}

/// Not paused, or the pause is over before the transaction can be valid.
fn not_paused(range: Interval, paused_until: Int) -> Bool {
  paused_until <= 0 || start_time(range) >= paused_until
}

/// Two agreeing, fresh prices for every token in `v` (other than ADA), or fail.
fn price_all(
  v: Value,
  s: Settings,
  refs: List<Input>,
  latest: Int,
) -> List<(PolicyId, AssetName, Price)> {
  list.filter_map(
    assets.flatten(v),
    fn(item) {
      let (p, n, _) = item
      if p == assets.ada_policy_id {
        None
      } else {
        expect Some(src) = price.source_for(
          s,
          types.Asset { policy_id: p, asset_name: n },
        )
        expect Agree(px) = price.read(refs, s, src, latest)
        Some((p, n, px))
      }
    },
  )
}

/// The vault's worth in lovelace at the given prices, rounded down or up.
fn worth(
  v: Value,
  priced: List<(PolicyId, AssetName, Price)>,
  round_up: Bool,
) -> Int {
  list.foldl(
    priced,
    assets.lovelace_of(v),
    fn(item, total) {
      let (p, n, px) = item
      total + part(assets.quantity_of(v, p, n), px, round_up)
    },
  )
}

fn part(q: Int, px: Price, round_up: Bool) -> Int {
  if round_up {
    ( q * px.num + px.den - 1 ) / px.den
  } else {
    q * px.num / px.den
  }
}

/// A rebalance keeps the vault's worth (less the allowed trading cost), and leaves no
/// token above its weight limit unless that token's weight went down.
pub fn rebalance_ok(
  held: Value,
  after: Value,
  priced: List<(PolicyId, AssetName, Price)>,
  risk: Risk,
) -> Bool {
  let before = worth(held, priced, True)
  let now = worth(after, priced, False)
  and {
    now > 0,
    now * bps >= before * ( bps - risk.max_value_loss_bps ),
    list.all(
      priced,
      fn(item) {
        let (p, n, px) = item
        let va = part(assets.quantity_of(after, p, n), px, False)
        let vb = part(assets.quantity_of(held, p, n), px, True)
        va * bps <= risk.max_weight_bps * now || va * before <= vb * now
      },
    ),
  }
}

/// Anything that grows must be ADA or on the approved-token list.
fn only_listed_come_in(held: Value, after: Value, s: Settings) -> Bool {
  list.all(
    assets.flatten(after),
    fn(item) {
      let (p, n, q) = item
      p == assets.ada_policy_id || q <= assets.quantity_of(held, p, n) || list.any(
        s.basket,
        fn(a) { a.policy_id == p && a.asset_name == n },
      )
    },
  )
}

/// Holdings unchanged except for extra ADA (for example to cover a larger datum).
fn only_ada_added(held: Value, after: Value) -> Bool {
  assets.without_lovelace(after) == assets.without_lovelace(held) && assets.lovelace_of(
    after,
  ) >= assets.lovelace_of(held)
}

/// The vault's holdings: its value without the vault NFT.
fn holdings(value: Value, policy_id: PolicyId) -> Value {
  assets.merge(value, assets.from_asset(policy_id, vault_name, -1))
}

fn start_time(range: Interval) -> Int {
  expect Finite(t) = range.lower_bound.bound_type
  t
}

fn end_time(range: Interval) -> Int {
  expect Finite(t) = range.upper_bound.bound_type
  t
}

fn is_vault(output: Output, policy_id: PolicyId) -> Bool {
  output.address.payment_credential == Script(policy_id) && assets.quantity_of(
    output.value,
    policy_id,
    vault_name,
  ) == 1
}

fn vault_outputs(outputs: List<Output>, policy_id: PolicyId) -> List<Output> {
  list.filter(
    outputs,
    fn(o) { assets.quantity_of(o.value, policy_id, vault_name) == 1 },
  )
}

fn only_ada_and_nft(output: Output, policy_id: PolicyId) -> Bool {
  assets.without_lovelace(output.value) == assets.from_asset(
    policy_id,
    vault_name,
    1,
  )
}

fn vault_datum(output: Output) -> VaultDatum {
  expect InlineDatum(raw) = output.datum
  expect d: VaultDatum = raw
  d
}

// ---------------------------------------------------------------------------
// Tests

const policy: PolicyId =
  #"00000000000000000000000000000000000000000000000000000001"

const min_policy: PolicyId =
  #"00000000000000000000000000000000000000000000000000000002"

const junk_policy: PolicyId =
  #"0000000000000000000000000000000000000000000000000000cafe"

const fsp_policy: PolicyId =
  #"0000000000000000000000000000000000000000000000000000f5b0"

const fs_hash: PolicyId =
  #"0000000000000000000000000000000000000000000000000000f5c0"

const pool_policy: PolicyId =
  #"0000000000000000000000000000000000000000000000000000d0e0"

const seed_ref = OutputReference { transaction_id: #"aa", output_index: 0 }

const vault_ref = OutputReference { transaction_id: #"bb", output_index: 0 }

fn vault_address() -> Address {
  address.from_script(policy)
}

fn treasury() -> Address {
  address.from_verification_key(#"7e")
}

/// ADASKET's key, and three stake pool operators' keys.
const adasket_key: VerificationKeyHash = #"ad"

const pool_keys: List<VerificationKeyHash> = [#"51", #"52", #"53"]

/// The approved-token list holds one token, MIN.
fn settings() -> Settings {
  Settings {
    basket: [types.Asset { policy_id: min_policy, asset_name: "MIN" }],
    fee_bps: 25,
    treasury: treasury(),
    oracle: fsp_policy,
    prices: [
      types.PriceSource {
        asset: types.Asset { policy_id: min_policy, asset_name: "MIN" },
        feed_id: "CER/MIN-ADA/",
        decimals: 6,
        pool: types.Asset { policy_id: pool_policy, asset_name: "MINPOOL" },
        pool_kind: ValuePool,
        min_pool_lovelace: 1_000_000_000,
      },
    ],
    risk: Risk {
      max_deviation_bps: 200,
      max_price_age: 3_600_000,
      max_weight_bps: 3_000,
      max_value_loss_bps: 50,
      pause_period: 86_400_000,
    },
  }
}

fn datum(shares: Int) -> VaultDatum {
  VaultDatum {
    shares,
    signer: adasket_key,
    approvers: pool_keys,
    approvals: 2,
    settings: settings(),
    fee_paid_until: 0,
    pending: None,
    paused_until: 0,
  }
}

/// ADASKET signs and two of the three stake pool operators approve.
fn signed(tx: Transaction) -> Transaction {
  Transaction { ..tx, extra_signatories: [#"ad", #"51", #"53"] }
}

/// ADASKET signs alone.
fn adasket_only(tx: Transaction) -> Transaction {
  Transaction { ..tx, extra_signatories: [#"ad"] }
}

/// Only the stake pool operators sign, without ADASKET.
fn pools_only(tx: Transaction) -> Transaction {
  Transaction { ..tx, extra_signatories: [#"51", #"52", #"53"] }
}

fn holding(lovelace: Int, min: Int) -> Value {
  assets.from_lovelace(lovelace) |> assets.add(min_policy, "MIN", min)
}

fn vault_with(value: Value, d: VaultDatum) -> Output {
  Output {
    address: vault_address(),
    value: assets.add(value, policy, vault_name, 1),
    datum: InlineDatum(d),
    reference_script: None,
  }
}

fn settle_tx(
  before: Value,
  shares_before: Int,
  after: Value,
  minted: Int,
) -> Transaction {
  Transaction {
    ..transaction.placeholder,
    inputs: [
      Input {
        output_reference: vault_ref,
        output: vault_with(before, datum(shares_before)),
      },
    ],
    outputs: [vault_with(after, datum(shares_before + minted))],
    mint: assets.from_asset(policy, share_name, minted),
  }
}

fn run(tx: Transaction, d: VaultDatum, r: VaultRedeemer) -> Bool {
  index.spend(seed_ref, Some(d), r, vault_ref, tx)
}

fn settles(tx: Transaction, shares_before: Int) -> Bool {
  run(tx, datum(shares_before), Settle)
}

/// The vault: 100 ADA and 1,000 MIN backing 100M shares.
fn base() -> Value {
  holding(100_000_000, 1_000)
}

// Deposits and withdrawals ---------------------------------------------------

test first_deposit_ok() {
  settles(
    signed(
      settle_tx(
        assets.from_lovelace(2_000_000),
        0,
        assets.from_lovelace(102_000_000),
        100_000_000,
      ),
    ),
    0,
  )
}

test fair_basket_deposit_ok() {
  // Adding 50% more of everything mints 50% more shares.
  settles(
    signed(
      settle_tx(base(), 100_000_000, holding(150_000_000, 1_500), 50_000_000),
    ),
    100_000_000,
  )
}

test deposit_short_on_a_token_fails() fail {
  // 50% more ADA but only 49.9% more MIN: the deposit is short on MIN.
  settles(
    signed(
      settle_tx(base(), 100_000_000, holding(150_000_000, 1_499), 50_000_000),
    ),
    100_000_000,
  )
}

test overmint_fails() fail {
  settles(
    signed(
      settle_tx(base(), 100_000_000, holding(150_000_000, 1_500), 50_000_001),
    ),
    100_000_000,
  )
}

test deposit_cannot_take_a_token_out() fail {
  settles(
    signed(settle_tx(base(), 100_000_000, holding(300_000_000, 900), 1)),
    100_000_000,
  )
}

test fair_redeem_in_kind_ok() {
  // Burning 40% of shares takes 40% of each token.
  settles(
    settle_tx(base(), 100_000_000, holding(60_000_000, 600), -40_000_000),
    100_000_000,
  )
}

test redeem_too_much_of_one_token_fails() fail {
  settles(
    settle_tx(base(), 100_000_000, holding(60_000_000, 599), -40_000_000),
    100_000_000,
  )
}

test withdrawal_needs_no_adasket_signature() {
  settles(
    settle_tx(base(), 100_000_000, holding(60_000_000, 600), -40_000_000),
    100_000_000,
  )
}

test adasket_cannot_take_more_than_a_fair_share() fail {
  // Even with ADASKET's signatures, nothing leaves without burning matching shares.
  settles(
    signed(settle_tx(base(), 100_000_000, holding(100_000_000, 900), 0)),
    100_000_000,
  )
}

test staking_rewards_ok() {
  settles(
    signed(settle_tx(base(), 100_000_000, holding(101_000_000, 1_000), 0)),
    100_000_000,
  )
}

test taking_ada_without_burning_fails() fail {
  settles(
    signed(settle_tx(base(), 100_000_000, holding(99_000_000, 1_000), 0)),
    100_000_000,
  )
}

test datum_must_match_shares() fail {
  let tx = signed(
    settle_tx(base(), 100_000_000, holding(150_000_000, 1_500), 50_000_000),
  )
  let lying = Transaction {
    ..tx,
    outputs: [vault_with(holding(150_000_000, 1_500), datum(1))],
  }
  settles(lying, 100_000_000)
}

// Approved-token list ----------------------------------------------------------

test unlisted_token_cannot_come_in() fail {
  let after = assets.add(base(), junk_policy, "junk", 1)
  settles(signed(settle_tx(base(), 100_000_000, after, 0)), 100_000_000)
}

test delisted_token_can_still_be_withdrawn() {
  // The vault holds a token that is no longer on the list; holders still get their share.
  let before = assets.add(base(), junk_policy, "OLD", 500)
  let after = assets.add(holding(60_000_000, 600), junk_policy, "OLD", 300)
  settles(settle_tx(before, 100_000_000, after, -40_000_000), 100_000_000)
}

test vault_must_stay_at_its_address() fail {
  let tx = signed(settle_tx(base(), 100_000_000, base(), 0))
  expect [o] = tx.outputs
  let moved = Output { ..o, address: address.from_verification_key(#"01") }
  settles(Transaction { ..tx, outputs: [moved] }, 100_000_000)
}

test settle_cannot_change_settings() fail {
  let tx = signed(settle_tx(base(), 100_000_000, base(), 0))
  expect [o] = tx.outputs
  let d = VaultDatum {
    ..datum(100_000_000),
    settings: Settings { ..settings(), fee_bps: 50 },
  }
  settles(
    Transaction { ..tx, outputs: [Output { ..o, datum: InlineDatum(d) }] },
    100_000_000,
  )
}

// Minting ----------------------------------------------------------------------

test mint_shares_needs_vault() fail {
  let tx = Transaction {
    ..transaction.placeholder,
    mint: assets.from_asset(policy, share_name, 1_000),
  }
  index.mint(seed_ref, Shares, policy, tx)
}

test mint_shares_with_vault_ok() {
  index.mint(
    seed_ref,
    Shares,
    policy,
    signed(
      settle_tx(base(), 100_000_000, holding(150_000_000, 1_500), 50_000_000),
    ),
  )
}

fn init_tx(d: VaultDatum) -> Transaction {
  Transaction {
    ..transaction.placeholder,
    inputs: [
      Input {
        output_reference: seed_ref,
        output: Output {
          address: address.from_verification_key(#"01"),
          value: assets.from_lovelace(10_000_000),
          datum: transaction.NoDatum,
          reference_script: None,
        },
      },
    ],
    outputs: [vault_with(assets.from_lovelace(2_000_000), d)],
    mint: assets.from_asset(policy, vault_name, 1),
  }
}

test init_ok() {
  index.mint(seed_ref, Init, policy, signed(init_tx(datum(0))))
}

test init_without_seed_fails() fail {
  let tx = Transaction { ..init_tx(datum(0)), inputs: [] }
  index.mint(seed_ref, Init, policy, signed(tx))
}

test init_without_adasket_fails() fail {
  index.mint(seed_ref, Init, policy, init_tx(datum(0)))
}

test init_without_pool_approvals_fails() fail {
  index.mint(seed_ref, Init, policy, adasket_only(init_tx(datum(0))))
}

test init_by_pools_without_adasket_fails() fail {
  index.mint(seed_ref, Init, policy, pools_only(init_tx(datum(0))))
}

test init_fee_above_cap_fails() fail {
  let d = VaultDatum {
    ..datum(0),
    settings: Settings { ..settings(), fee_bps: 51 },
  }
  index.mint(seed_ref, Init, policy, signed(init_tx(d)))
}

test init_cannot_list_its_own_shares() fail {
  let d = VaultDatum {
    ..datum(0),
    settings: Settings {
      ..settings(),
      basket: [types.Asset { policy_id: policy, asset_name: share_name }],
    },
  }
  index.mint(seed_ref, Init, policy, signed(init_tx(d)))
}

/// After any fair deposit and its full redemption, the vault never ends with less
/// of any token than it started with (checked over many sizes, including awkward ones).
test round_trip_never_drains() {
  let sizes = [
    1, 3, 7, 999, 2_000_000, 3_333_333, 123_456_789, 1_000_000_000_000,
  ]
  list.all(
    sizes,
    fn(ada0) {
      list.all(
        sizes,
        fn(shares) {
          list.all(
            sizes,
            fn(add) {
              let ada = ada0 + 2_000_000
              let tok = ada0 * 3 + 7
              let minted = add * shares / ada
              // The depositor adds enough of the token, rounded up.
              let tok_add = ( minted * tok + shares - 1 ) / shares
              if minted <= 0 {
                True
              } else {
                let held = holding(ada, tok)
                let after = holding(ada + add, tok + tok_add)
                let shares2 = shares + minted
                let pay_ada = minted * ( ada + add ) / shares2
                let pay_tok = minted * ( tok + tok_add ) / shares2
                let final = holding(
                  ada + add - pay_ada,
                  tok + tok_add - pay_tok,
                )
                and {
                  fair_settlement(shares, held, after, minted),
                  fair_settlement(shares2, after, final, -minted),
                  ada + add - pay_ada >= ada,
                  tok + tok_add - pay_tok >= tok,
                }
              }
            },
          )
        },
      )
    },
  )
}

// Control model: ADASKET approves changes; withdrawals never need it. ------------

test deposit_without_adasket_fails() fail {
  settles(
    settle_tx(base(), 100_000_000, holding(150_000_000, 1_500), 50_000_000),
    100_000_000,
  )
}

test deposit_needs_only_adasket() {
  let tx = settle_tx(
    base(),
    100_000_000,
    holding(150_000_000, 1_500),
    50_000_000,
  )
  settles(adasket_only(tx), 100_000_000)
}

test pools_cannot_let_deposits_in_without_adasket() fail {
  let tx = settle_tx(
    base(),
    100_000_000,
    holding(150_000_000, 1_500),
    50_000_000,
  )
  settles(pools_only(tx), 100_000_000)
}

test stranger_signatures_do_not_count() fail {
  let tx = settle_tx(
    base(),
    100_000_000,
    holding(150_000_000, 1_500),
    50_000_000,
  )
  settles(
    Transaction { ..tx, extra_signatories: [#"b1", #"b2", #"b3"] },
    100_000_000,
  )
}

fn with_next_admins(
  tx: Transaction,
  next: List<VerificationKeyHash>,
  t: Int,
) -> Transaction {
  expect [o] = tx.outputs
  let d = VaultDatum { ..datum(100_000_000), approvers: next, approvals: t }
  Transaction { ..tx, outputs: [Output { ..o, datum: InlineDatum(d) }] }
}

test changing_adasket_keys_needs_approval() fail {
  let tx = settle_tx(base(), 100_000_000, base(), 0)
  settles(with_next_admins(tx, [#"e1"], 1), 100_000_000)
}

test withdrawal_cannot_sneak_in_a_key_change() fail {
  let tx = settle_tx(base(), 100_000_000, holding(60_000_000, 600), -40_000_000)
  expect [o] = tx.outputs
  let d = VaultDatum { ..datum(60_000_000), approvers: [#"e1"], approvals: 1 }
  settles(
    Transaction { ..tx, outputs: [Output { ..o, datum: InlineDatum(d) }] },
    100_000_000,
  )
}

test pool_approvers_can_be_replaced_with_approval() {
  let tx = signed(settle_tx(base(), 100_000_000, base(), 0))
  settles(with_next_admins(tx, [#"51", #"53", #"54"], 2), 100_000_000)
}

test adasket_alone_cannot_replace_the_approvers() fail {
  let tx = adasket_only(settle_tx(base(), 100_000_000, base(), 0))
  settles(with_next_admins(tx, [#"e1"], 1), 100_000_000)
}

test keys_must_stay_usable() fail {
  // Needing more approvals than there are approvers would lock the vault's admin forever.
  let tx = signed(settle_tx(base(), 100_000_000, base(), 0))
  settles(with_next_admins(tx, [#"51"], 2), 100_000_000)
}

test adasket_cannot_approve_itself() fail {
  // ADASKET's own key can't also count as a pool approval.
  let tx = signed(settle_tx(base(), 100_000_000, base(), 0))
  settles(with_next_admins(tx, [#"ad", #"51"], 2), 100_000_000)
}

// Service fee --------------------------------------------------------------------

const day: Int = 86_400_000

fn from(t: Int) -> Interval {
  interval.after(t)
}

fn between(a: Int, b: Int) -> Interval {
  interval.between(a, b)
}

/// A fee transaction: `minted` new shares to `to`, at time `now`.
fn fee_tx(minted: Int, now: Int, to: Address) -> Transaction {
  Transaction {
    ..transaction.placeholder,
    inputs: [
      Input {
        output_reference: vault_ref,
        output: vault_with(base(), datum(100_000_000)),
      },
    ],
    outputs: [
      vault_with(
        base(),
        VaultDatum {
          ..datum(100_000_000),
          shares: 100_000_000 + minted,
          fee_paid_until: now,
        },
      ),
      Output {
        address: to,
        value: assets.from_lovelace(2_000_000)
          |> assets.add(policy, share_name, minted),
        datum: transaction.NoDatum,
        reference_script: None,
      },
    ],
    mint: assets.from_asset(policy, share_name, minted),
    validity_range: from(now),
  }
}

test fee_for_one_year_ok() {
  // 0.25% of 100M shares over a year: 250,000 shares, no signature needed.
  run(fee_tx(250_000, 365 * day, treasury()), datum(100_000_000), CollectFee)
}

test fee_above_the_rate_fails() fail {
  run(fee_tx(250_001, 365 * day, treasury()), datum(100_000_000), CollectFee)
}

test fee_is_pro_rata() {
  // 73 days is a fifth of a year: 50,000 shares.
  run(fee_tx(50_000, 73 * day, treasury()), datum(100_000_000), CollectFee)
}

test fee_must_go_to_the_treasury() fail {
  run(
    fee_tx(250_000, 365 * day, address.from_verification_key(#"0bad")),
    datum(100_000_000),
    CollectFee,
  )
}

test fee_cannot_take_tokens_out() fail {
  let tx = fee_tx(250_000, 365 * day, treasury())
  expect [v, t] = tx.outputs
  run(
    Transaction {
      ..tx,
      outputs: [
        Output { ..v, value: assets.add(v.value, min_policy, "MIN", -1) },
        t,
      ],
    },
    datum(100_000_000),
    CollectFee,
  )
}

test fee_cannot_be_charged_twice_for_the_same_time() fail {
  let paid = VaultDatum { ..datum(100_000_000), fee_paid_until: 365 * day }
  let tx = fee_tx(1, 365 * day, treasury())
  run(tx, paid, CollectFee)
}

test fee_hard_cap_holds_even_at_the_cap() {
  // At the 0.50% cap a year's fee is 500,000 shares, and no more.
  and {
    fee_within_rate(100_000_000, max_fee_bps, year_ms, 500_000),
    !fee_within_rate(100_000_000, max_fee_bps, year_ms, 500_001),
  }
}

// Settings changes wait 7 days -----------------------------------------------------

fn proposal(effective_at: Int) -> VaultDatum {
  VaultDatum {
    ..datum(100_000_000),
    pending: Some(
      Pending {
        settings: Settings {
          ..settings(),
          basket: [
            types.Asset { policy_id: min_policy, asset_name: "MIN" },
            types.Asset { policy_id: junk_policy, asset_name: "NEW" },
          ],
          prices: [
            types.PriceSource {
              asset: types.Asset { policy_id: junk_policy, asset_name: "NEW" },
              feed_id: "CER/NEW-ADA/",
              decimals: 0,
              pool: types.Asset {
                policy_id: pool_policy,
                asset_name: "NEWPOOL",
              },
              pool_kind: ValuePool,
              min_pool_lovelace: 1_000_000_000,
            },
            ..settings().prices
          ],
        },
        effective_at,
      },
    ),
  }
}

fn change_tx(
  before: VaultDatum,
  after: VaultDatum,
  range: Interval,
) -> Transaction {
  Transaction {
    ..transaction.placeholder,
    inputs: [
      Input { output_reference: vault_ref, output: vault_with(base(), before) },
    ],
    outputs: [vault_with(base(), after)],
    validity_range: range,
  }
}

test propose_change_ok() {
  // Sent before day 1, so it may apply from day 8.
  let tx = signed(
    change_tx(datum(100_000_000), proposal(8 * day), between(0, day)),
  )
  run(tx, datum(100_000_000), ProposeChange)
}

test propose_change_needs_adasket() fail {
  let tx = change_tx(datum(100_000_000), proposal(8 * day), between(0, day))
  run(tx, datum(100_000_000), ProposeChange)
}

test propose_change_needs_pool_approvals() fail {
  let tx = adasket_only(
    change_tx(datum(100_000_000), proposal(8 * day), between(0, day)),
  )
  run(tx, datum(100_000_000), ProposeChange)
}

test pools_cannot_propose_without_adasket() fail {
  let tx = pools_only(
    change_tx(datum(100_000_000), proposal(8 * day), between(0, day)),
  )
  run(tx, datum(100_000_000), ProposeChange)
}

test propose_change_shorter_than_7_days_fails() fail {
  let tx = signed(
    change_tx(datum(100_000_000), proposal(8 * day - 1), between(0, day)),
  )
  run(tx, datum(100_000_000), ProposeChange)
}

test propose_fee_above_cap_fails() fail {
  let p = VaultDatum {
    ..datum(100_000_000),
    pending: Some(
      Pending {
        settings: Settings { ..settings(), fee_bps: 51 },
        effective_at: 8 * day,
      },
    ),
  }
  let tx = signed(change_tx(datum(100_000_000), p, between(0, day)))
  run(tx, datum(100_000_000), ProposeChange)
}

test propose_cannot_change_settings_now() fail {
  let p = proposal(8 * day)
  let now = VaultDatum { ..p, settings: Settings { ..settings(), fee_bps: 50 } }
  let tx = signed(change_tx(datum(100_000_000), now, between(0, day)))
  run(tx, datum(100_000_000), ProposeChange)
}

fn applied(now: Int) -> VaultDatum {
  expect Some(p) = proposal(8 * day).pending
  VaultDatum {
    ..datum(100_000_000),
    settings: p.settings,
    pending: None,
    fee_paid_until: now,
  }
}

test apply_after_delay_ok_by_anyone() {
  let tx = change_tx(proposal(8 * day), applied(8 * day), from(8 * day))
  run(tx, proposal(8 * day), ApplyChange)
}

test apply_before_delay_fails() fail {
  let tx = change_tx(proposal(8 * day), applied(8 * day - 1), from(8 * day - 1))
  run(tx, proposal(8 * day), ApplyChange)
}

test apply_cannot_push_the_fee_clock_ahead() fail {
  let tx = change_tx(proposal(8 * day), applied(400 * day), from(8 * day))
  run(tx, proposal(8 * day), ApplyChange)
}

test cancel_change_ok() {
  let tx = signed(change_tx(proposal(8 * day), datum(100_000_000), from(day)))
  run(tx, proposal(8 * day), CancelChange)
}

test adasket_alone_can_cancel_a_change() {
  let tx = adasket_only(
    change_tx(proposal(8 * day), datum(100_000_000), from(day)),
  )
  run(tx, proposal(8 * day), CancelChange)
}

test cancel_change_needs_adasket() fail {
  let tx = change_tx(proposal(8 * day), datum(100_000_000), from(day))
  run(tx, proposal(8 * day), CancelChange)
}

test propose_listing_without_a_price_source_fails() fail {
  let p = VaultDatum {
    ..datum(100_000_000),
    pending: Some(
      Pending {
        settings: Settings {
          ..settings(),
          basket: [
            types.Asset { policy_id: min_policy, asset_name: "MIN" },
            types.Asset { policy_id: junk_policy, asset_name: "NEW" },
          ],
        },
        effective_at: 8 * day,
      },
    ),
  }
  let tx = signed(change_tx(datum(100_000_000), p, between(0, day)))
  run(tx, datum(100_000_000), ProposeChange)
}

test propose_unsafe_price_limits_fails() fail {
  // A 20% price gap would switch the protection off; the hard cap is 10%.
  let p = VaultDatum {
    ..datum(100_000_000),
    pending: Some(
      Pending {
        settings: Settings {
          ..settings(),
          risk: Risk { ..settings().risk, max_deviation_bps: 2_000 },
        },
        effective_at: 8 * day,
      },
    ),
  }
  let tx = signed(change_tx(datum(100_000_000), p, between(0, day)))
  run(tx, datum(100_000_000), ProposeChange)
}

// Prices, rebalancing and the pause --------------------------------------------------

/// Orcfax's pointer: says which Fact Statement script holds real prices.
fn fsp_input() -> Input {
  Input {
    output_reference: OutputReference { transaction_id: #"f0", output_index: 0 },
    output: Output {
      address: address.from_script(fsp_policy),
      value: assets.from_lovelace(2_000_000)
        |> assets.add(fsp_policy, types.fsp_token_name, 1),
      datum: InlineDatum(fs_hash),
      reference_script: None,
    },
  }
}

/// An Orcfax statement: 1 MIN = num / denom ADA, made at `at`.
fn statement(policy_of_token: PolicyId, num: Int, denom: Int, at: Int) -> Input {
  Input {
    output_reference: OutputReference { transaction_id: #"f1", output_index: 0 },
    output: Output {
      address: address.from_script(policy_of_token),
      value: assets.from_lovelace(2_000_000)
        |> assets.add(policy_of_token, "", 1),
      datum: InlineDatum(
        price.OrcfaxDatum {
          statement: price.OrcfaxStatement {
            feed_id: "CER/MIN-ADA/3",
            created_at: at,
            body: price.Rational { num, denom },
          },
          context: Void,
        },
      ),
      reference_script: None,
    },
  }
}

/// A MIN/ADA pool holding `ada` ADA and `min` whole MIN.
fn pool(ada: Int, min: Int) -> Input {
  Input {
    output_reference: OutputReference { transaction_id: #"f2", output_index: 0 },
    output: Output {
      address: address.from_script(#"00"),
      value: assets.from_lovelace(ada * 1_000_000)
        |> assets.add(min_policy, "MIN", min * 1_000_000)
        |> assets.add(pool_policy, "MINPOOL", 1),
      datum: transaction.NoDatum,
      reference_script: None,
    },
  }
}

const now: Int = 864_000_000

/// Oracle and pool both say 1 MIN = 0.02 ADA, priced a minute ago.
fn good_prices() -> List<Input> {
  [
    fsp_input(),
    statement(fs_hash, 2, 100, now - 60_000),
    pool(2_000_000, 100_000_000),
  ]
}

/// The vault: 100,000 ADA and 2.5M MIN (worth 50,000 ADA), so MIN is 33% of 150,000.
fn big() -> Value {
  assets.from_lovelace(100_000_000_000)
    |> assets.add(min_policy, "MIN", 2_500_000_000_000)
}

fn trade_tx(after: Value, refs: List<Input>, d: VaultDatum) -> Transaction {
  Transaction {
    ..transaction.placeholder,
    inputs: [
      Input { output_reference: vault_ref, output: vault_with(big(), d) },
    ],
    reference_inputs: refs,
    outputs: [vault_with(after, d)],
    validity_range: between(now - 60_000, now),
  }
}

/// Sell 500,000 MIN (worth 10,000 ADA) for `ada` lovelace.
fn sell(lovelace: Int) -> Value {
  assets.from_lovelace(100_000_000_000 + lovelace)
    |> assets.add(min_policy, "MIN", 2_000_000_000_000)
}

test rebalance_sell_ok() {
  // 9,960 ADA back for 10,000 ADA of MIN: a 40 ADA cost, inside the 0.5% allowance.
  run(
    signed(trade_tx(sell(9_960_000_000), good_prices(), datum(100))),
    datum(100),
    Rebalance,
  )
}

test rebalance_losing_too_much_fails() fail {
  // 9,000 ADA back: 1,000 ADA lost, more than 0.5% of the 150,000 ADA vault.
  run(
    signed(trade_tx(sell(9_000_000_000), good_prices(), datum(100))),
    datum(100),
    Rebalance,
  )
}

test rebalance_needs_adasket() fail {
  run(
    trade_tx(sell(9_960_000_000), good_prices(), datum(100)),
    datum(100),
    Rebalance,
  )
}

test rebalance_needs_pool_approvals() fail {
  run(
    adasket_only(trade_tx(sell(9_960_000_000), good_prices(), datum(100))),
    datum(100),
    Rebalance,
  )
}

test pools_cannot_rebalance_without_adasket() fail {
  run(
    pools_only(trade_tx(sell(9_960_000_000), good_prices(), datum(100))),
    datum(100),
    Rebalance,
  )
}

test rebalance_above_weight_limit_fails() fail {
  // Buying more MIN takes it from 33% to 40% of the vault, over the 30% limit.
  let after = assets.from_lovelace(90_000_000_000)
    |> assets.add(min_policy, "MIN", 3_000_000_000_000)
  run(signed(trade_tx(after, good_prices(), datum(100))), datum(100), Rebalance)
}

test rebalance_with_stale_oracle_fails() fail {
  let old = [
    fsp_input(),
    statement(fs_hash, 2, 100, now - 3_600_001),
    pool(2_000_000, 100_000_000),
  ]
  run(
    signed(trade_tx(sell(9_960_000_000), old, datum(100))),
    datum(100),
    Rebalance,
  )
}

test rebalance_with_disagreeing_prices_fails() fail {
  // The pool says 0.025 ADA, 25% above the oracle.
  let bad = [
    fsp_input(),
    statement(fs_hash, 2, 100, now - 60_000),
    pool(2_500_000, 100_000_000),
  ]
  run(
    signed(trade_tx(sell(9_960_000_000), bad, datum(100))),
    datum(100),
    Rebalance,
  )
}

test rebalance_with_a_fake_oracle_fails() fail {
  // A statement from a script Orcfax's pointer does not name is ignored.
  let fake = [
    fsp_input(),
    statement(junk_policy, 2, 100, now - 60_000),
    pool(2_000_000, 100_000_000),
  ]
  run(
    signed(trade_tx(sell(9_960_000_000), fake, datum(100))),
    datum(100),
    Rebalance,
  )
}

test rebalance_while_paused_fails() fail {
  let paused = VaultDatum { ..datum(100), paused_until: now + 1 }
  run(
    signed(trade_tx(sell(9_960_000_000), good_prices(), paused)),
    paused,
    Rebalance,
  )
}

fn pause_tx(refs: List<Input>, until: Int) -> Transaction {
  let d = VaultDatum { ..datum(100), paused_until: until }
  Transaction {
    ..transaction.placeholder,
    inputs: [
      Input {
        output_reference: vault_ref,
        output: vault_with(big(), datum(100)),
      },
    ],
    reference_inputs: refs,
    outputs: [vault_with(big(), d)],
    validity_range: between(now - 60_000, now),
  }
}

const one_day: Int = 86_400_000

test anyone_can_pause_when_prices_disagree() {
  let bad = [
    fsp_input(),
    statement(fs_hash, 2, 100, now - 60_000),
    pool(2_500_000, 100_000_000),
  ]
  run(pause_tx(bad, now + one_day), datum(100), Pause)
}

test pause_without_evidence_fails() fail {
  run(pause_tx(good_prices(), now + one_day), datum(100), Pause)
}

test adasket_can_pause_any_time() {
  run(adasket_only(pause_tx([], now + one_day)), datum(100), Pause)
}

test pause_must_last_the_full_period() fail {
  run(signed(pause_tx([], now + one_day - 1)), datum(100), Pause)
}

fn paused_settle(before: Value, after: Value, minted: Int) -> Transaction {
  let d0 = VaultDatum { ..datum(100_000_000), paused_until: now + one_day }
  let d1 = VaultDatum { ..d0, shares: 100_000_000 + minted }
  Transaction {
    ..transaction.placeholder,
    inputs: [
      Input { output_reference: vault_ref, output: vault_with(before, d0) },
    ],
    outputs: [vault_with(after, d1)],
    mint: assets.from_asset(policy, share_name, minted),
    validity_range: between(now, now + 60_000),
  }
}

test deposit_while_paused_fails() fail {
  run(
    signed(paused_settle(base(), holding(150_000_000, 1_500), 50_000_000)),
    VaultDatum { ..datum(100_000_000), paused_until: now + one_day },
    Settle,
  )
}

test withdrawal_while_paused_ok() {
  run(
    paused_settle(base(), holding(60_000_000, 600), -40_000_000),
    VaultDatum { ..datum(100_000_000), paused_until: now + one_day },
    Settle,
  )
}

fn resume_tx() -> Transaction {
  let d0 = VaultDatum { ..datum(100), paused_until: now + one_day }
  Transaction {
    ..transaction.placeholder,
    inputs: [
      Input { output_reference: vault_ref, output: vault_with(big(), d0) },
    ],
    outputs: [vault_with(big(), datum(100))],
  }
}

test adasket_can_resume() {
  run(
    signed(resume_tx()),
    VaultDatum { ..datum(100), paused_until: now + one_day },
    Resume,
  )
}

test resume_needs_adasket() fail {
  run(
    resume_tx(),
    VaultDatum { ..datum(100), paused_until: now + one_day },
    Resume,
  )
}

test resume_needs_pool_approvals() fail {
  run(
    adasket_only(resume_tx()),
    VaultDatum { ..datum(100), paused_until: now + one_day },
    Resume,
  )
}

test pools_cannot_pause_without_adasket_or_evidence() fail {
  run(pools_only(pause_tx([], now + one_day)), datum(100), Pause)
}

// Minswap V2 pools and price source settings ------------------------------------------

/// Minswap's pool authentication policy and the "MSP" NFT every Minswap V2 pool holds.
const msp_policy: PolicyId =
  #"d6aae2059baee188f74917493cf7637e679cd219bdfbbf4dcbeb1d0b"

const msp_name: AssetName = #"4d5350"

/// The same vault, but MIN is priced against a Minswap V2 pool.
fn minswap_datum(shares: Int) -> VaultDatum {
  let s = settings()
  VaultDatum {
    ..datum(shares),
    settings: Settings {
      ..s,
      prices: [
        types.PriceSource {
          asset: types.Asset { policy_id: min_policy, asset_name: "MIN" },
          feed_id: "CER/MIN-ADA/",
          decimals: 6,
          pool: types.Asset { policy_id: msp_policy, asset_name: msp_name },
          pool_kind: MinswapV2,
          min_pool_lovelace: 1_000_000_000,
        },
      ],
    },
  }
}

/// A Minswap V2 pool of ADA against `token`, with reserves of `ada` whole ADA and `qty`
/// whole tokens in its datum. The UTxO also holds ADA that isn't a reserve.
fn minswap_pool(n: Int, token: types.Asset, ada: Int, qty: Int) -> Input {
  Input {
    output_reference: OutputReference { transaction_id: #"f3", output_index: n },
    output: Output {
      address: address.from_script(#"d6ba"),
      value: assets.from_lovelace(ada * 1_000_000 + 504_500_000)
        |> assets.add(token.policy_id, token.asset_name, qty * 1_000_000)
        |> assets.add(msp_policy, msp_name, 1),
      datum: InlineDatum(
        price.MinswapV2Pool {
          pool_batching_stake_credential: Void,
          asset_a: types.Asset { policy_id: "", asset_name: "" },
          asset_b: token,
          total_liquidity: 1_000_000,
          reserve_a: ada * 1_000_000,
          reserve_b: qty * 1_000_000,
          base_fee_a_numerator: 30,
          base_fee_b_numerator: 30,
          fee_sharing_numerator_opt: None,
          allow_dynamic_fee: False,
        },
      ),
      reference_script: None,
    },
  }
}

const min_asset: types.Asset = types.Asset { policy_id: min_policy, asset_name: "MIN" }

const snek_asset: types.Asset = types.Asset { policy_id: junk_policy, asset_name: "SNEK" }

/// Oracle and the Minswap pool both say 1 MIN = 0.02 ADA; another pair's pool is also
/// shown, holding the same Minswap NFT.
fn minswap_prices() -> List<Input> {
  [
    fsp_input(),
    statement(fs_hash, 2, 100, now - 60_000),
    minswap_pool(0, snek_asset, 50_000, 1_000),
    minswap_pool(1, min_asset, 2_000_000, 100_000_000),
  ]
}

test rebalance_with_minswap_v2_prices_ok() {
  let d = minswap_datum(100)
  run(signed(trade_tx(sell(9_960_000_000), minswap_prices(), d)), d, Rebalance)
}

test rebalance_with_a_thin_minswap_pool_fails() fail {
  let d = minswap_datum(100)
  let refs = [
    fsp_input(),
    statement(fs_hash, 2, 100, now - 60_000),
    minswap_pool(1, min_asset, 900, 45_000),
  ]
  run(signed(trade_tx(sell(9_960_000_000), refs, d)), d, Rebalance)
}

test rebalance_with_only_another_minswap_pair_fails() fail {
  let d = minswap_datum(100)
  let refs = [
    fsp_input(),
    statement(fs_hash, 2, 100, now - 60_000),
    minswap_pool(0, snek_asset, 2_000_000, 100_000_000),
  ]
  run(signed(trade_tx(sell(9_960_000_000), refs, d)), d, Rebalance)
}

test anyone_can_pause_when_minswap_disagrees() {
  // The Minswap pool says 0.025 ADA, 25% above the oracle.
  let d = minswap_datum(100)
  let bad = [
    fsp_input(),
    statement(fs_hash, 2, 100, now - 60_000),
    minswap_pool(1, min_asset, 2_500_000, 100_000_000),
  ]
  let tx = pause_tx(bad, now + one_day)
  let tx =
    Transaction {
      ..tx,
      inputs: [
        Input { output_reference: vault_ref, output: vault_with(big(), d) },
      ],
      outputs: [
        vault_with(big(), VaultDatum { ..d, paused_until: now + one_day }),
      ],
    }
  run(tx, d, Pause)
}

test thin_minswap_pool_cannot_trigger_a_pause() fail {
  // A pool too thin to trust is no evidence, however far off its price is.
  let d = minswap_datum(100)
  let bad = [
    fsp_input(),
    statement(fs_hash, 2, 100, now - 60_000),
    minswap_pool(1, min_asset, 900, 10_000),
  ]
  let tx = pause_tx(bad, now + one_day)
  let tx =
    Transaction {
      ..tx,
      inputs: [
        Input { output_reference: vault_ref, output: vault_with(big(), d) },
      ],
      outputs: [
        vault_with(big(), VaultDatum { ..d, paused_until: now + one_day }),
      ],
    }
  run(tx, d, Pause)
}

test older_statement_cannot_trigger_a_pause() fail {
  // Both statements are fresh, but only the newest counts, and it agrees with the pool.
  let d = minswap_datum(100)
  let refs = [
    fsp_input(),
    statement(fs_hash, 3, 100, now - 600_000),
    Input {
      ..statement(fs_hash, 2, 100, now - 60_000),
      output_reference: OutputReference { transaction_id: #"f4", output_index: 0 },
    },
    minswap_pool(1, min_asset, 2_000_000, 100_000_000),
  ]
  let tx = pause_tx(refs, now + one_day)
  let tx =
    Transaction {
      ..tx,
      inputs: [
        Input { output_reference: vault_ref, output: vault_with(big(), d) },
      ],
      outputs: [
        vault_with(big(), VaultDatum { ..d, paused_until: now + one_day }),
      ],
    }
  run(tx, d, Pause)
}

/// A proposal that changes only MIN's price source.
fn source_proposal(src: types.PriceSource) -> VaultDatum {
  VaultDatum {
    ..datum(100_000_000),
    pending: Some(
      Pending {
        settings: Settings { ..settings(), prices: [src] },
        effective_at: 8 * day,
      },
    ),
  }
}

test propose_switch_to_minswap_v2_ok() {
  expect [src] = minswap_datum(0).settings.prices
  let p = source_proposal(src)
  let tx = signed(change_tx(datum(100_000_000), p, between(0, day)))
  run(tx, datum(100_000_000), ProposeChange)
}

test propose_feed_id_without_slash_fails() fail {
  expect [src] = settings().prices
  let p = source_proposal(types.PriceSource { ..src, feed_id: "CER/MIN-ADA" })
  let tx = signed(change_tx(datum(100_000_000), p, between(0, day)))
  run(tx, datum(100_000_000), ProposeChange)
}

test propose_pool_minimum_below_floor_fails() fail {
  expect [src] = settings().prices
  let p = source_proposal(types.PriceSource { ..src, min_pool_lovelace: 1 })
  let tx = signed(change_tx(datum(100_000_000), p, between(0, day)))
  run(tx, datum(100_000_000), ProposeChange)
}
