//// ADASKET · The Cardano Market · https://adasket.net
//// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
//// SPDX-License-Identifier: Apache-2.0
////
//// Deposit and redemption requests, so many users can join one vault settlement
//// (batching) instead of all fighting over the single vault UTxO.
////
//// - Fill: anyone (a batcher) may fill a request, but only in a transaction that also
////   spends the vault, and only by paying the owner at least `min_out`, plus at least
////   `min_tokens` of each basket token (a redemption pays out in kind). The payment
////   carries the request's own reference as its datum, so one payment can never count
////   for two requests.
//// - Cancel: the owner can always take the request back, with no one's permission.

use adasket/types.{
  Amount, Cancel, Deposit, Fill, Redeem, RequestDatum, RequestRedeemer,
  share_name, vault_name,
}
use aiken/collection/list
use cardano/address.{Script, VerificationKey}
use cardano/assets.{PolicyId}
use cardano/transaction.{
  InlineDatum, Input, Output, OutputReference, Transaction,
}

validator request(vault_policy: PolicyId) {
  spend(
    datum: Option<RequestDatum>,
    redeemer: RequestRedeemer,
    own_ref: OutputReference,
    self: Transaction,
  ) {
    expect Some(RequestDatum { owner, kind, min_out, min_tokens }) = datum
    when redeemer is {
      Cancel -> list.has(self.extra_signatories, owner)
      Fill -> {
        expect
          list.any(
            self.inputs,
            fn(i) {
              i.output.address.payment_credential == Script(vault_policy) && assets.quantity_of(
                i.output.value,
                vault_policy,
                vault_name,
              ) == 1
            },
          )
        list.any(
          self.outputs,
          fn(o) {
            let tagged: Data = own_ref
            and {
              o.address.payment_credential == VerificationKey(owner),
              o.datum == InlineDatum(tagged),
              when kind is {
                Deposit ->
                  assets.quantity_of(o.value, vault_policy, share_name) >= min_out
                Redeem -> assets.lovelace_of(o.value) >= min_out
              },
              list.all(
                min_tokens,
                fn(m) {
                  assets.quantity_of(o.value, m.policy_id, m.asset_name) >= m.quantity
                },
              ),
            }
          },
        )
      }
    }
  }

  else(_) {
    fail
  }
}

// ---------------------------------------------------------------------------
// Tests

const policy: PolicyId =
  #"00000000000000000000000000000000000000000000000000000001"

const owner_key = #"0101"

const req_ref = OutputReference { transaction_id: #"cc", output_index: 1 }

fn vault_input() -> Input {
  Input {
    output_reference: OutputReference { transaction_id: #"bb", output_index: 0 },
    output: Output {
      address: address.from_script(policy),
      value: assets.from_lovelace(100_000_000)
        |> assets.add(policy, vault_name, 1),
      datum: transaction.NoDatum,
      reference_script: None,
    },
  }
}

fn pay_owner(shares: Int, lovelace: Int, tag: OutputReference) -> Output {
  let tagged: Data = tag
  Output {
    address: address.from_verification_key(owner_key),
    value: assets.from_lovelace(lovelace)
      |> assets.add(policy, share_name, shares),
    datum: InlineDatum(tagged),
    reference_script: None,
  }
}

fn deposit_datum(min_out: Int) -> Option<RequestDatum> {
  Some(
    RequestDatum { owner: owner_key, kind: Deposit, min_out, min_tokens: [] },
  )
}

test owner_can_cancel() {
  let tx = Transaction {
    ..transaction.placeholder,
    extra_signatories: [owner_key],
  }
  request.spend(policy, deposit_datum(1), Cancel, req_ref, tx)
}

test stranger_cannot_cancel() fail {
  let tx = Transaction { ..transaction.placeholder, extra_signatories: [#"02"] }
  request.spend(policy, deposit_datum(1), Cancel, req_ref, tx)
}

test fill_deposit_ok() {
  let tx = Transaction {
    ..transaction.placeholder,
    inputs: [vault_input()],
    outputs: [pay_owner(50_000_000, 2_000_000, req_ref)],
  }
  request.spend(policy, deposit_datum(50_000_000), Fill, req_ref, tx)
}

test fill_without_vault_fails() fail {
  let tx = Transaction {
    ..transaction.placeholder,
    outputs: [pay_owner(50_000_000, 2_000_000, req_ref)],
  }
  request.spend(policy, deposit_datum(50_000_000), Fill, req_ref, tx)
}

test fill_underpaid_fails() fail {
  let tx = Transaction {
    ..transaction.placeholder,
    inputs: [vault_input()],
    outputs: [pay_owner(49_999_999, 2_000_000, req_ref)],
  }
  request.spend(policy, deposit_datum(50_000_000), Fill, req_ref, tx)
}

test one_payment_cannot_fill_two_requests() fail {
  // The payment is tagged for another request, so it does not count for this one.
  let other = OutputReference { transaction_id: #"cc", output_index: 2 }
  let tx = Transaction {
    ..transaction.placeholder,
    inputs: [vault_input()],
    outputs: [pay_owner(50_000_000, 2_000_000, other)],
  }
  request.spend(policy, deposit_datum(50_000_000), Fill, req_ref, tx)
}

const min_policy: PolicyId =
  #"00000000000000000000000000000000000000000000000000000002"

fn redeem_datum() -> Option<RequestDatum> {
  Some(
    RequestDatum {
      owner: owner_key,
      kind: Redeem,
      min_out: 40_000_000,
      min_tokens: [
        Amount { policy_id: min_policy, asset_name: "MIN", quantity: 400 },
      ],
    },
  )
}

fn redeem_tx(min: Int) -> Transaction {
  let o = pay_owner(0, 40_000_000, req_ref)
  Transaction {
    ..transaction.placeholder,
    inputs: [vault_input()],
    outputs: [
      Output { ..o, value: assets.add(o.value, min_policy, "MIN", min) },
    ],
  }
}

test fill_redeem_in_kind_ok() {
  request.spend(policy, redeem_datum(), Fill, req_ref, redeem_tx(400))
}

test batcher_cannot_keep_the_tokens() fail {
  // The owner gets the ADA but the batcher keeps some MIN.
  request.spend(policy, redeem_datum(), Fill, req_ref, redeem_tx(399))
}
