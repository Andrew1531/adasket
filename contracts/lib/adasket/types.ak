//// ADASKET · The Cardano Market · https://adasket.net
//// Copyright (c) 2026 LAD MEDIA. ADASKET is a project of LAD MEDIA. https://github.com/Andrew1531/adasket
//// SPDX-License-Identifier: Apache-2.0
////
//// Shared types for the ADASKET Top 5 Index contracts (Testnet milestone 3: basket tokens,
//// approved-token list, service fee, price checks and the safety pause).
////
//// Control model (whitepaper section 12): ADASKET approves everything that changes
//// the baskets. Nobody, ADASKET included, can take a holder's share or stop a withdrawal.

use aiken/crypto.{VerificationKeyHash}
use cardano/address.{Address}
use cardano/assets.{AssetName, PolicyId}

/// Name of the one-off NFT that marks the real vault UTxO.
pub const vault_name: ByteArray = "vault"

/// Name of the Index share token.
pub const share_name: ByteArray = "ADASKET5"

/// Hard cap on the service fee, in basis points per year: 50 = 0.50%. No signature can
/// set a higher fee (whitepaper section 11).
pub const max_fee_bps: Int = 50

/// Changes to the approved-token list, the fee or the treasury wait this long:
/// 7 days in milliseconds (whitepaper sections 5.3 and 12).
pub const change_delay: Int = 604_800_000

/// One year in milliseconds, for the yearly fee.
pub const year_ms: Int = 31_536_000_000

/// Basis points in 100%.
pub const bps: Int = 10_000

/// Most tokens a basket may list, so the vault stays cheap to spend.
pub const max_basket: Int = 10

/// A token, by policy and name.
pub type Asset {
  policy_id: PolicyId,
  asset_name: AssetName,
}

/// Where a basket token's price comes from. Two independent sources must agree before
/// the vault trades or accepts deposits (whitepaper section 9.2).
pub type PriceSource {
  /// The token being priced.
  asset: Asset,
  /// The Orcfax feed for it, as a prefix ending in "/", for example "CER/MIN-ADA/"
  /// (price of 1 token in ADA). Orcfax may add a version after the slash
  /// ("CER/MIN-ADA/3"), so statements are matched by prefix, and the closing slash
  /// stops "CER/MIN-ADAX/" from matching.
  feed_id: ByteArray,
  /// The token's decimal places, to turn the feed's whole-token price into
  /// lovelace per smallest unit.
  decimals: Int,
  /// The NFT that marks the DEX pool (token/ADA) used as the second source.
  pool: Asset,
  /// How to read that pool's reserves.
  pool_kind: PoolKind,
  /// The pool must hold at least this much ADA in its reserves, so a thin pool that is
  /// cheap to push around can't be used to trigger a pause or pass a check.
  min_pool_lovelace: Int,
}

/// How a DEX pool keeps its reserves.
pub type PoolKind {
  /// The pool's NFT is unique to the pool, and its reserves are simply what the pool
  /// UTxO holds: its ADA over its token.
  ValuePool
  /// Minswap V2. Every Minswap V2 pool holds the same authentication NFT (the "MSP"
  /// token of Minswap's authen policy), so the pool is found by the pair named in its
  /// datum, and the reserves are read from the datum: the UTxO also holds ADA that
  /// isn't part of the reserves (the locked minimum and Minswap's fee share).
  MinswapV2
}

/// Safety limits. All of them sit under hard caps in the contract.
pub type Risk {
  /// How far apart the two prices may be, in basis points (200 = 2%).
  max_deviation_bps: Int,
  /// How old the oracle price may be, in milliseconds.
  max_price_age: Int,
  /// Most any one token may be of the vault's value after a rebalance, in basis points.
  max_weight_bps: Int,
  /// Most value a rebalance may lose to trading costs, in basis points (50 = 0.5%).
  max_value_loss_bps: Int,
  /// How long a pause lasts, in milliseconds.
  pause_period: Int,
}

/// Hard caps on the safety limits, so no settings change can switch the protection off.
pub const max_deviation_cap: Int = 1_000

pub const max_price_age_cap: Int = 86_400_000

pub const max_value_loss_cap: Int = 200

pub const min_pause_period: Int = 3_600_000

pub const max_pause_period: Int = 604_800_000

/// The least ADA a price pool may be set to need in its reserves: 1,000 ADA. Settings
/// can ask for more, never less.
pub const min_pool_lovelace_floor: Int = 1_000_000_000

/// Most decimal places a token may be set to have.
pub const max_decimals: Int = 19

/// The token name of Orcfax's Fact Statement Pointer NFT (CIP-67 label 000de140).
pub const fsp_token_name: ByteArray = #"000de140"

/// At least this much of a token.
pub type Amount {
  policy_id: PolicyId,
  asset_name: AssetName,
  quantity: Int,
}

/// What can only change after the 7-day delay.
pub type Settings {
  /// The approved-token list: the only tokens (besides ADA) that may come into the vault.
  basket: List<Asset>,
  /// ADASKET's service fee, basis points per year (25 = 0.25%), never above max_fee_bps.
  fee_bps: Int,
  /// ADASKET's public treasury address, which receives the fee.
  treasury: Address,
  /// Policy ID of Orcfax's Fact Statement Pointer, which says where real Orcfax
  /// prices live.
  oracle: PolicyId,
  /// One price source per token the vault may value (every listed token needs one).
  prices: List<PriceSource>,
  /// Safety limits.
  risk: Risk,
}

/// A change waiting out its delay.
pub type Pending {
  settings: Settings,
  /// POSIX time (ms) from which the change may be applied.
  effective_at: Int,
}

/// State kept in the vault UTxO.
pub type VaultDatum {
  /// Index shares in circulation.
  shares: Int,
  /// ADASKET's signing key. ADASKET is the only signer: every admin action starts here.
  signer: VerificationKeyHash,
  /// The approvers: keys held by independent Cardano stake pool operators. They can't
  /// act on their own; they approve what ADASKET signs.
  approvers: List<VerificationKeyHash>,
  /// How many approvers must also sign the bigger actions (for example 2 of 3).
  approvals: Int,
  /// The settings in force.
  settings: Settings,
  /// POSIX time (ms) up to which the service fee has been taken.
  fee_paid_until: Int,
  /// A settings change waiting out its 7-day delay, if any.
  pending: Option<Pending>,
  /// POSIX time (ms) until which deposits and rebalancing are paused (0 = not paused).
  /// Withdrawals are never paused.
  paused_until: Int,
}

pub type VaultRedeemer {
  /// Deposit, withdraw or add rewards: shares change against a fair change in holdings.
  Settle
  /// Mint the service fee, as new shares, to the treasury. Nothing leaves the vault.
  CollectFee
  /// ADASKET proposes new settings; they wait 7 days.
  ProposeChange
  /// After the delay, anyone may put the proposed settings into force.
  ApplyChange
  /// ADASKET withdraws its proposal.
  CancelChange
  /// ADASKET trades basket tokens: only with two agreeing, fresh prices, within the
  /// weight limits, and without losing more than the allowed trading cost.
  Rebalance
  /// Pause deposits and rebalancing. Anyone may do it by showing two fresh prices that
  /// disagree; ADASKET may do it any time.
  Pause
  /// ADASKET ends a pause early.
  Resume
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
  /// Least the owner accepts of each other token (a redemption pays out in kind).
  min_tokens: List<Amount>,
}

pub type RequestRedeemer {
  /// The owner takes the request back at any time (escape hatch for requests).
  Cancel
  /// A batcher fills it in the same transaction that settles the vault.
  Fill
}
