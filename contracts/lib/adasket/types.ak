//// ADASKET · The Cardano Market · https://adasket.net
//// Copyright (c) 2026 ADASKET. https://github.com/Andrew1531/adasket
//// SPDX-License-Identifier: Apache-2.0
////
//// Shared types for the ADASKET Top 5 Index contracts (Testnet milestone 1: ADA only).
////
//// Control model (whitepaper section 12): ADASKET approves everything that changes
//// the baskets. Nobody, ADASKET included, can take a holder's share or stop a withdrawal.

use aiken/crypto.{VerificationKeyHash}

/// Name of the one-off NFT that marks the real vault UTxO.
pub const vault_name: ByteArray = "vault"

/// Name of the Index share token.
pub const share_name: ByteArray = "ADASKET5"

/// State kept in the vault UTxO.
pub type VaultDatum {
  /// Index shares in circulation.
  shares: Int,
  /// ADASKET's signing keys (the company multisig).
  admins: List<VerificationKeyHash>,
  /// How many of those keys must sign to approve an action (for example 2 of 3).
  threshold: Int,
}

/// The vault has one action: settle a change in shares against a change in ADA.
pub type VaultRedeemer {
  Settle
}

pub type MintRedeemer {
  /// Create the vault, once, by spending the seed UTxO.
  Init
  /// Mint or burn Index shares; only valid while the vault is spent.
  Shares
}

pub type RequestKind {
  /// ADA locked in the request, to be turned into shares.
  Deposit
  /// Shares locked in the request, to be turned back into ADA.
  Redeem
}

/// A user's pending deposit or redemption, waiting for any batcher to fill it.
pub type RequestDatum {
  owner: VerificationKeyHash,
  kind: RequestKind,
  /// Least the owner accepts: shares for a deposit, lovelace for a redemption.
  min_out: Int,
}

pub type RequestRedeemer {
  /// The owner takes the request back at any time (escape hatch for requests).
  Cancel
  /// A batcher fills it in the same transaction that settles the vault.
  Fill
}
