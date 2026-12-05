//// ADASKET · The Cardano Market · https://adasket.net
//// Copyright (c) 2026 ADASKET. https://github.com/Andrew1531/adasket
//// SPDX-License-Identifier: Apache-2.0
////
//// Index vault and share token, one script: the share token's policy ID is the vault's
//// script hash, so shares can only exist against this vault.
////
//// Milestone 1 holds ADA only. Basket assets, prices, pause and staking come next.
////
//// Who controls what:
//// - ADASKET (its multisig: `threshold` of `admins` must sign) approves creating the vault,
////   every deposit, every change to the basket, and any change to its own signing keys.
//// - Withdrawals never need ADASKET: a holder can always burn shares and take their
////   fair part of the vault. ADASKET can never take anyone's share.
////
//// Rules:
//// - Init: spending a seed UTxO creates the vault NFT once, in a vault with 0 shares.
//// - Shares are minted or burned only in a transaction that spends the vault.
//// - Depositing: shares minted <= ADA added x shares / ADA in vault (rounds for the vault).
//// - Redeeming: ADA taken <= shares burned x ADA in vault / shares (rounds for the vault).
//// - Withdrawals need no one's permission: a holder can redeem directly, so the vault
////   still pays out with no batcher and no team (escape hatch).

use adasket/types.{
  Init, MintRedeemer, Settle, Shares, VaultDatum, VaultRedeemer, share_name,
  vault_name,
}
use aiken/collection/dict
use aiken/collection/list
use aiken/crypto.{VerificationKeyHash}
use cardano/address.{Address, Script}
use cardano/assets.{PolicyId}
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
        let VaultDatum { shares, admins, threshold } = vault_datum(vault)
        expect valid_admins(admins, threshold)
        expect approved(self.extra_signatories, admins, threshold)
        shares == 0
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
    _redeemer: VaultRedeemer,
    own_ref: OutputReference,
    self: Transaction,
  ) {
    expect Some(VaultDatum { shares, admins, threshold }) = datum
    expect Some(own) = transaction.find_input(self.inputs, own_ref)
    expect Script(policy_id) = own.output.address.payment_credential
    // Only the real vault can be settled, and only one at a time.
    expect is_vault(own.output, policy_id)
    expect [_] = list.filter(
      self.inputs,
      fn(i) { is_vault(i.output, policy_id) },
    )
    expect [next] = vault_outputs(self.outputs, policy_id)
    // Same address, so staking stays the same.
    expect next.address == own.output.address
    expect only_ada_and_nft(next, policy_id)
    let  
        VaultDatum {
          shares: next_shares,
          admins: next_admins,
          threshold: next_threshold,
        }
      = vault_datum(next)
    let delta = assets.quantity_of(self.mint, policy_id, share_name)
    let adasket_approved = approved(self.extra_signatories, admins, threshold)
    // Withdrawals never need ADASKET. Everything else does.
    expect delta < 0 || adasket_approved
    // ADASKET's signing keys change only with ADASKET's approval, and stay usable.
    expect
      next_admins == admins && next_threshold == threshold || adasket_approved
    expect valid_admins(next_admins, next_threshold)
    expect next_shares == shares + delta
    expect next_shares >= 0
    let ada_in = assets.lovelace_of(own.output.value)
    let ada_change = assets.lovelace_of(next.value) - ada_in
    fair_settlement(shares, ada_in, delta, ada_change)
  }

  else(_) {
    fail
  }
}

/// The share-price rule. Rounding always favors the vault, so no one can drain it
/// with many small transactions.
pub fn fair_settlement(
  shares: Int,
  ada_in: Int,
  delta: Int,
  ada_change: Int,
) -> Bool {
  if delta > 0 {
    if shares == 0 {
      // First deposit: 1 share per lovelace added.
      ada_change > 0 && delta <= ada_change
    } else {
      ada_change > 0 && delta * ada_in <= ada_change * shares
    }
  } else if delta < 0 {
    let burned = -delta
    let taken = -ada_change
    taken * shares <= burned * ada_in
  } else {
    // No shares change: ADA may only come in (staking rewards, donations).
    ada_change >= 0
  }
}

/// True when at least `threshold` of ADASKET's keys signed the transaction.
pub fn approved(
  signers: List<VerificationKeyHash>,
  admins: List<VerificationKeyHash>,
  threshold: Int,
) -> Bool {
  list.count(admins, fn(a) { list.has(signers, a) }) >= threshold
}

/// A usable signer set: no duplicates, and a threshold between 1 and the number of keys.
fn valid_admins(admins: List<VerificationKeyHash>, threshold: Int) -> Bool {
  threshold >= 1 && threshold <= list.length(admins) && list.unique(admins) == admins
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

const seed_ref = OutputReference { transaction_id: #"aa", output_index: 0 }

const vault_ref = OutputReference { transaction_id: #"bb", output_index: 0 }

fn vault_address() -> Address {
  address.from_script(policy)
}

const admins: List<VerificationKeyHash> = [#"a1", #"a2", #"a3"]

/// Two of ADASKET's three keys sign.
fn signed(tx: Transaction) -> Transaction {
  Transaction { ..tx, extra_signatories: [#"a1", #"a3"] }
}

fn vault_out(lovelace: Int, shares: Int) -> Output {
  Output {
    address: vault_address(),
    value: assets.from_lovelace(lovelace)
      |> assets.add(policy, vault_name, 1),
    datum: InlineDatum(VaultDatum { shares, admins, threshold: 2 }),
    reference_script: None,
  }
}

fn settle_tx(
  ada_before: Int,
  shares_before: Int,
  ada_after: Int,
  minted: Int,
) -> Transaction {
  Transaction {
    ..transaction.placeholder,
    inputs: [
      Input {
        output_reference: vault_ref,
        output: vault_out(ada_before, shares_before),
      },
    ],
    outputs: [vault_out(ada_after, shares_before + minted)],
    mint: assets.from_asset(policy, share_name, minted),
  }
}

fn settles(tx: Transaction, shares_before: Int) -> Bool {
  index.spend(
    seed_ref,
    Some(VaultDatum { shares: shares_before, admins, threshold: 2 }),
    Settle,
    vault_ref,
    tx,
  )
}

test first_deposit_ok() {
  settles(signed(settle_tx(2_000_000, 0, 102_000_000, 100_000_000)), 0)
}

test fair_deposit_ok() {
  // 100 ADA backs 100M shares; adding 50 ADA mints 50M shares.
  settles(
    signed(settle_tx(100_000_000, 100_000_000, 150_000_000, 50_000_000)),
    100_000_000,
  )
}

test overmint_fails() fail {
  settles(
    signed(settle_tx(100_000_000, 100_000_000, 150_000_000, 50_000_001)),
    100_000_000,
  )
}

test fair_redeem_ok() {
  settles(
    settle_tx(100_000_000, 100_000_000, 60_000_000, -40_000_000),
    100_000_000,
  )
}

test overdraw_fails() fail {
  settles(
    settle_tx(100_000_000, 100_000_000, 59_999_999, -40_000_000),
    100_000_000,
  )
}

test staking_rewards_ok() {
  settles(
    signed(settle_tx(100_000_000, 100_000_000, 101_000_000, 0)),
    100_000_000,
  )
}

test taking_ada_without_burning_fails() fail {
  settles(
    signed(settle_tx(100_000_000, 100_000_000, 99_000_000, 0)),
    100_000_000,
  )
}

test datum_must_match_shares() fail {
  let tx = signed(settle_tx(100_000_000, 100_000_000, 150_000_000, 50_000_000))
  let lying = Transaction { ..tx, outputs: [vault_out(150_000_000, 1)] }
  settles(lying, 100_000_000)
}

test foreign_token_in_vault_fails() fail {
  let tx = signed(settle_tx(100_000_000, 100_000_000, 100_000_000, 0))
  expect [o] = tx.outputs
  let junk = Output { ..o, value: assets.add(o.value, #"cafe", "junk", 1) }
  settles(Transaction { ..tx, outputs: [junk] }, 100_000_000)
}

test vault_must_stay_at_its_address() fail {
  let tx = signed(settle_tx(100_000_000, 100_000_000, 100_000_000, 0))
  expect [o] = tx.outputs
  let moved = Output { ..o, address: address.from_verification_key(#"01") }
  settles(Transaction { ..tx, outputs: [moved] }, 100_000_000)
}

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
    signed(settle_tx(100_000_000, 100_000_000, 150_000_000, 50_000_000)),
  )
}

test init_ok() {
  let tx = Transaction {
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
    outputs: [vault_out(2_000_000, 0)],
    mint: assets.from_asset(policy, vault_name, 1),
  }
  index.mint(seed_ref, Init, policy, signed(tx))
}

test init_without_seed_fails() fail {
  let tx = Transaction {
    ..transaction.placeholder,
    outputs: [vault_out(2_000_000, 0)],
    mint: assets.from_asset(policy, vault_name, 1),
  }
  index.mint(seed_ref, Init, policy, tx)
}

/// After any fair deposit and its full redemption, the vault never ends with less
/// ADA than it started with (checked over many sizes, including awkward ones).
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
              let minted = add * shares / ada
              if minted <= 0 {
                True
              } else {
                let ada2 = ada + add
                let shares2 = shares + minted
                let payout = minted * ada2 / shares2
                and {
                  fair_settlement(shares, ada, minted, add),
                  fair_settlement(shares2, ada2, -minted, -payout),
                  ada2 - payout >= ada,
                  !fair_settlement(shares, ada, minted + 1, add) || add * shares >= (
                    minted + 1
                  ) * ada,
                }
              }
            },
          )
        },
      )
    },
  )
}

// ---------------------------------------------------------------------------
// Control model: ADASKET approves changes; withdrawals never need it.

test deposit_without_adasket_fails() fail {
  settles(
    settle_tx(100_000_000, 100_000_000, 150_000_000, 50_000_000),
    100_000_000,
  )
}

test deposit_with_only_one_of_two_signatures_fails() fail {
  let tx = settle_tx(100_000_000, 100_000_000, 150_000_000, 50_000_000)
  settles(Transaction { ..tx, extra_signatories: [#"a2"] }, 100_000_000)
}

test stranger_signatures_do_not_count() fail {
  let tx = settle_tx(100_000_000, 100_000_000, 150_000_000, 50_000_000)
  settles(
    Transaction { ..tx, extra_signatories: [#"b1", #"b2", #"b3"] },
    100_000_000,
  )
}

test withdrawal_needs_no_adasket_signature() {
  // A holder burns 40 shares and takes 40 ADA with nobody else signing.
  settles(
    settle_tx(100_000_000, 100_000_000, 60_000_000, -40_000_000),
    100_000_000,
  )
}

test adasket_cannot_take_more_than_a_fair_share() fail {
  // Even with ADASKET's signatures, ADA can't leave without burning matching shares.
  settles(
    signed(settle_tx(100_000_000, 100_000_000, 90_000_000, 0)),
    100_000_000,
  )
}

fn with_next_admins(
  tx: Transaction,
  next: List<VerificationKeyHash>,
  t: Int,
) -> Transaction {
  expect [o] = tx.outputs
  let d = VaultDatum { shares: 100_000_000, admins: next, threshold: t }
  Transaction { ..tx, outputs: [Output { ..o, datum: InlineDatum(d) }] }
}

test changing_adasket_keys_needs_approval() fail {
  let tx = settle_tx(100_000_000, 100_000_000, 100_000_000, 0)
  settles(with_next_admins(tx, [#"e1"], 1), 100_000_000)
}

test withdrawal_cannot_sneak_in_a_key_change() fail {
  let tx = settle_tx(100_000_000, 100_000_000, 60_000_000, -40_000_000)
  expect [o] = tx.outputs
  let d = VaultDatum { shares: 60_000_000, admins: [#"e1"], threshold: 1 }
  settles(
    Transaction { ..tx, outputs: [Output { ..o, datum: InlineDatum(d) }] },
    100_000_000,
  )
}

test adasket_can_rotate_its_keys() {
  let tx = signed(settle_tx(100_000_000, 100_000_000, 100_000_000, 0))
  settles(with_next_admins(tx, [#"a1", #"a3", #"a4"], 2), 100_000_000)
}

test keys_must_stay_usable() fail {
  // A threshold higher than the number of keys would lock ADASKET out forever.
  let tx = signed(settle_tx(100_000_000, 100_000_000, 100_000_000, 0))
  settles(with_next_admins(tx, [#"a1"], 2), 100_000_000)
}

test init_without_adasket_fails() fail {
  let tx = Transaction {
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
    outputs: [vault_out(2_000_000, 0)],
    mint: assets.from_asset(policy, vault_name, 1),
  }
  index.mint(seed_ref, Init, policy, tx)
}
