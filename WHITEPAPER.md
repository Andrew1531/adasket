<p align="center">
  <img src="assets/adasket-logo.jpg" alt="ADASKET, The Cardano Market" width="640">
</p>

# ADASKET Whitepaper

**The Cardano Market: invest in Cardano projects and get things built**

> **Status:** Draft v0.11, for community feedback. Not final.
> **Date:** December 2026 (v0.2 adds the Builder Score, Section 8.4; v0.3 adds wallet-only access, Sections 4, 9.4 and 10; v0.4 adds other income and fee rules, Sections 11.1 and 11.2; v0.5 adds the full Index rulebook with token health checks, Section 5.3, insider checks in the Builder Score, Section 8.4, and the project data sources, Section 9.5; v0.6 sets the control model: ADASKET approves every basket change, holders can always withdraw, Sections 4 and 12; v0.7 adds the post-quantum plan, Sections 10 and 16, updates the escape hatch, security and roadmap progress, Sections 9.3, 10 and 15, and refreshes market figures, Sections 2.4 and 13; v0.8 settles the ADASKET5 receipt token and parallel vaults, Sections 5.1, 9.1 and 11, and the Apache-2.0 licence; v0.9 adds the token track record and conflict-of-interest rules and the approved-token list, Section 5.3, and sets the service fee with a hard cap in the contract, Sections 11 and 12, and names LAD MEDIA as the company behind ADASKET, Section 12; v0.10 sets the price safety rules, with Orcfax and DEX prices, the safety pause and rebalancing limits, Section 5.4, and moves the testnet to Preview, Sections 10 and 15; v0.11 sets who signs: ADASKET is the only signer and independent stake pool operators approve its bigger actions, Sections 5.3, 5.4, 10, 11.2 and 12)
> **Network:** Cardano mainnet (Layer 1)
> **A project of:** LAD MEDIA ([ladmedia.co](https://ladmedia.co))
> **License:** Apache-2.0 (open source), copyright LAD MEDIA. See LICENSE and NOTICE in the repository.
> **Website:** [adasket.net](https://adasket.net)
> **Official X account:** [@adasket_](https://x.com/adasket_)

Items marked **[TBD]** are open decisions. Feedback is welcome through GitHub Issues.

---

## Contents

1. [Summary](#1-summary)
2. [The Problem](#2-the-problem)
3. [The Vision: The Cardano Market](#3-the-vision-the-cardano-market)
4. [Design Principles](#4-design-principles)
5. [Phase 1: The Cardano Top 5 Index](#5-phase-1-the-cardano-top-5-index)
6. [Phase 2: Build Your Own Basket](#6-phase-2-build-your-own-basket)
7. [Phase 3: The Marketplace](#7-phase-3-the-marketplace)
8. [Phase 4: Go Public (Milestone-Protected Project Funding)](#8-phase-4-go-public-milestone-protected-project-funding)
9. [Technical Architecture](#9-technical-architecture)
10. [Security](#10-security)
11. [Fees and Sustainability](#11-fees-and-sustainability)
12. [Governance and Upgrades](#12-governance-and-upgrades)
13. [Market Context](#13-market-context)
14. [Lessons From Earlier Attempts](#14-lessons-from-earlier-attempts)
15. [Roadmap](#15-roadmap)
16. [Risks](#16-risks)
17. [Open Questions](#17-open-questions)
18. [Glossary](#18-glossary)
19. [References](#19-references)

---

## 1. Summary

ADASKET is a crypto-only, non-custodial investment platform built directly on Cardano.

It lets anyone with a Cardano wallet:

- **Invest in the Cardano ecosystem with one token** through a rules-based index of leading Cardano projects, with ADA staking rewards built in.
- **Build their own basket** from the Cardano tokens they already hold.
- **Discover and research projects** through clear profiles and public listing standards.
- **Fund new Cardano projects** through milestone-protected escrow, where a builder receives each tranche only after delivering the matching milestone.

There is no fiat anywhere in the platform. Everything is crypto. In this document, **mainnet ADA** means ADA and tokens on Cardano mainnet, and **testnet ADA** means worthless test tokens used during development.

Users keep control of their funds at all times. Withdrawals must always work, even if the ADASKET team, website or servers disappear.

---

## 2. The Problem

### 2.1 Builders can't get funded

Funding for Cardano builders is shrinking and getting harder to win:

- Project Catalyst's 2026 pilot selected 12 projects from 117 applications for a grant pool of 2 million ADA [1].
- Input Output cut its 2026 treasury request to about half of the previous year's, as it begins reducing its reliance on community money [2].
- Treasury votes for core infrastructure have failed. Blockfrost, an API that much of the ecosystem depends on, is winding down after its community-ownership proposal didn't secure a mandate [3].
- Established projects have closed. TapTools, an analytics platform, is winding down, and JPG Store shut down in May 2026 [4].

Good projects die between "small grant" and "real investment." Cardano has no open, community-driven way to fund builders that also protects the people funding them.

### 2.2 Investors can't navigate the ecosystem

Someone who believes in Cardano but wants more than ADA faces a lot of friction:

- They have to research dozens of projects with no standard information.
- They have to buy and track many tokens by hand.
- They can't easily judge which projects are real, active and safe.
- They often don't understand where staking rewards come from or how they grow.

### 2.3 Trust has been damaged

Across crypto, launchpads have often handed raised funds to teams on day one, and some of those projects then disappeared. Investors need protection built into the system itself, not promises.

### 2.4 Liquidity is thin

All of Cardano DeFi held about $41.5M in value locked, with about $1.6M per day in DEX volume, as of late November 2026 [5]. Any product that trades tokens has to be designed for this reality: careful rebalancing, liquidity minimums and deposit caps.

---

## 3. The Vision: The Cardano Market

The long-term goal is a **"Cardano stock market"**: one place to invest in the Cardano economy and fund what gets built next. It is delivered in four phases, and each phase must be live, audited and earning before the next begins.

| Phase | Product | What users get |
|---|---|---|
| **1** | **Cardano Top 5 Index** | One token holding a basket of top Cardano projects, plus ADA staking rewards |
| **2** | **Build Your Own Basket** | Pick your own tokens and weights, using tokens you already hold |
| **3** | **The Marketplace** | Project profiles, listing standards and multiple indexes |
| **4** | **Go Public** | Fund new Cardano projects through milestone-protected escrow |

All four phases run on the same core technology: a non-custodial vault that holds a basket of tokens and issues a share token representing ownership of that basket.

---

## 4. Design Principles

1. **ADASKET runs the baskets; holders own their share.** Smart contracts hold the assets. ADASKET approves everything that changes a basket, but can never take a holder's share or stop a withdrawal.
2. **Cardano Layer 1 only.** No sidechains and no bridges. The platform doesn't depend on infrastructure that can disappear.
3. **Crypto only.** No fiat deposits, withdrawals or banking.
4. **Rules, not discretion.** Index membership, weights and rebalancing follow a published rulebook.
5. **Audit before mainnet ADA.** No mainnet deposits until an independent audit is complete and its findings are fixed.
6. **Guarded launch.** Deposit caps start low and rise only as the system proves itself.
7. **Guaranteed exit.** Withdrawals must work even if the team, website or batchers go offline.
8. **Sustainable from day one.** A small protocol fee funds operations. The platform must not depend on treasury votes to survive.
9. **Full transparency.** Open-source code, a published audit and a live public holdings page.
10. **One product at a time.** Each phase ships, proves itself and earns before the next begins.
11. **Wallet-only access.** No usernames, no passwords and no personal data. A connected Cardano wallet is the only way into the platform: your wallet is your account.

---

## 5. Phase 1: The Cardano Top 5 Index

### 5.1 How it works (plain English)

1. A user deposits ADA (or, later, any token in the index).
2. They receive **ADASKET5 receipt tokens** representing their share of the basket. A receipt is proof of ownership, like a claim ticket; it is not a coin ADASKET promotes.
3. The vault holds the five index tokens in set proportions, plus ADA.
4. The vault's ADA is delegated to stake pools, earning staking rewards.
5. The basket is rebalanced on a fixed schedule according to the rulebook.
6. At any time, the user returns their index tokens and receives their share of the basket's value.

### 5.2 Why five, not ten

Current Cardano liquidity is too thin for a larger index to rebalance safely (see Section 2.4). The index starts with **five** constituents and grows toward ten only as eligible liquidity grows.

### 5.3 The Index Rulebook (draft)

> **Draft numbers, open for feedback.** Every threshold below is a starting proposal. They will be tuned with community input and tested on the Cardano testnet (Preview) before launch.

The Index holds **working Cardano platforms with real utility**, through their tokens. It does not hold tokens just because they trade.

#### 5.3.1 Entry rules (all required)

| # | Rule | Draft threshold |
|---|---|---|
| 1 | **Live platform on Cardano mainnet** | Launched at least **12 months** ago |
| 2 | **Real usage** | At least **1,000 transactions** in the last 30 days, or at least **$1M** of value locked |
| 3 | **Native Cardano token** | Not a stablecoin, wrapped asset or token without a platform behind it |
| 4 | **Token utility** | Using the platform requires or rewards holding, staking, locking or spending the token (for example fee discounts, collateral or governance with real power). A yes/no check. |
| 5 | **Audited** | A public audit report for the contracts that hold user funds |
| 6 | **Active development** | Public commits or releases in the last 90 days |
| 7 | **Liquidity** | 30-day average daily DEX volume of at least **₳50,000**, and a ₳10,000 trade moves the price by **2% or less** |
| 8 | **Insider transparency** | Team and treasury wallets are disclosed, and team/investor tokens follow a public vesting schedule, enforced on-chain where possible |
| 9 | **No unlock cliff ahead** | Scheduled unlocks over the next 90 days are below **5%** of circulating supply |
| 10 | **Token track record** | The token itself has traded on Cardano DEXes for at least **12 months**, so its price history, holder base and unlocks can be judged. A young token from an older platform waits. |
| 11 | **No conflict of interest** | No token issued, advised or materially held by ADASKET's founders or team, by the stake pool operators who approve ADASKET's actions, or by a project any of them is part of. These tokens are never eligible, whatever their data shows. The team and the approvers disclose their holdings. |

Among the platforms that pass every rule, the five with the highest **free-float market value** (circulating supply × price) are selected. A newcomer replaces a current member only if its free-float value is at least **20% higher**, so the Index doesn't churn on small moves.

Stablecoins are held separately as a defensive reserve, not as Index members.

**Approved-token list.** The vault contract only accepts tokens on an on-chain approved list. Adding or removing a token needs ADASKET's signature plus approval from independent stake pool operators (Section 12), and takes effect only after a **7-day delay**, published on GitHub and the official channels, so holders can review the change and withdraw first if they disagree. Withdrawals are never affected by the list.

#### 5.3.2 Token health checks (weighting)

These come from community feedback. They measure whether a token has a real economic link to its platform. They adjust weights; they are not entry gates, because many Cardano tokens are still governance-only and revenue data is patchy.

| Check | What it measures | Effect |
|---|---|---|
| **Real yield** | Platform revenue going to token holders over 90 days, minus new tokens issued (emissions and unlocks) over the same period | Positive: weight **×1.2**. Negative (rewards are mostly newly printed tokens): weight **×0.8** |
| **Holder revenue share** | Share of protocol fees paid to stakers, used for buybacks or burned, verified on-chain | Above 0%: weight **×1.1** |
| **Unlock overhang** | Circulating value ÷ fully diluted value (float-to-FDV) | Below 50%: weight capped at **10%** |
| **Insider selling** | Disclosed team or treasury wallets selling into DEX liquidity outside the public vesting schedule | Removed at the next rebalance (see Removal) |

All of these are read from public on-chain data and published with each rebalance, so anyone can check them.

#### 5.3.3 Weighting and caps

- **ADA staking base: 40%** of the vault (draft). ADA makes up roughly 88% of Cardano ecosystem market value [6], so pure market-cap weighting would make the Index almost all ADA. ADA is held as the staking base and is not ranked as a member.
- **The five members share the other 60%.** Starting weights follow the **square root** of each member's free-float value, which keeps the largest project from dominating. The health checks in 5.3.2 then adjust them, and weights are re-normalised.
- **Per-member limits:** at most **30%** and at least **10%** of the member share.

#### 5.3.4 Rebalancing

- **Weights:** rebalanced every **6 epochs** (30 days).
- **Members:** reviewed every **18 epochs** (90 days), when entry rules are re-checked and changes take effect.
- **Trade size limit:** no single rebalance trade may exceed **2%** of that token's DEX liquidity. Larger moves are split across several transactions or epochs.
- **Before every rebalance:** the data behind each decision (usage, liquidity, health checks) is published, and the trades are announced in advance.

#### 5.3.5 Removal

- A member that fails an entry rule at **two monthly checks in a row** is removed at the next rebalance.
- **Emergency removal** applies when a project is exploited, abandoned, delisted from major DEXes, or caught selling insider tokens outside its vesting schedule. **[TBD]**: who triggers it and how (see Section 12).
- Removed members can re-enter once they pass every rule again for 90 days.

#### 5.3.6 Choosing the first five

The first members will be selected in public. ADASKET's indexer (Section 9.5) screens every Cardano platform against rules 1, 2, 7 and 10 automatically. The shortlist is posted on GitHub for the community to check the remaining rules, such as audits, utility and vesting, before the testnet Index is built. The shortlist is a data screen, not a recommendation.

### 5.4 Pricing and NAV

The value of one index token (its **Net Asset Value**, or NAV) is the total value of the vault's holdings divided by the number of index tokens in circulation.

- Prices come from **at least two independent sources**: the **Orcfax** oracle and a **DEX pool** of the token against ADA. (Charli3, the other Cardano oracle, stopped running its feeds in 2026.) Which feed and pool price each token is part of the settings, so changing a price source waits 7 days like any other settings change.
- The vault only trades when both prices are **fresh** (draft: oracle price under 1 hour old) and **agree** (draft: within 2%). A stale or missing price simply blocks trading until fresh prices return.
- If the two sources disagree, **anyone** can pause the vault by showing the two prices on-chain, and ADASKET can pause it at any time. A pause stops **deposits and rebalancing** for a set period (draft: 24 hours). Ending it early needs ADASKET's signature plus stake pool approvals.
- A rebalance may lose at most a small trading cost (draft: 0.5% of the vault's value), and may not leave any token above its weight limit unless that token's weight went down.
- Every one of these limits sits under a hard cap in the contract (for example, prices may never be allowed to differ by more than 10%), so no settings change can switch the protection off.
- **Withdrawals in kind**, meaning the user receives their actual share of each token, remain available even while prices are paused.

Price and oracle logic is part of the audited code, not added after the audit.

### 5.5 Staking (made clear)

ADA held in the vault is delegated to independent, unsaturated stake pools. Staking rewards on Cardano come mainly from the protocol reserve, distributed every five-day epoch, and the network-wide rate is roughly 2–3% per year [7]. Staked ADA is never locked, and Cardano has no slashing.

Every user sees a plain dashboard:

> Your vault share: X ADA staked → earned Y ADA this epoch → ~Z% per year → paid every 5 days.

Stake pool selection rules: **[TBD]**, e.g. saturation under 80%, low margin, consistent block production, and a preference for independent operators.

---

## 6. Phase 2: Build Your Own Basket

The Phase 1 vault, with one change: **the user chooses the tokens and weights.**

- Users can deposit tokens they already hold ("in-kind"), so they don't have to sell them for ADA first.
- Only tokens that meet the platform's listing standards can be included.
- Users choose a rebalancing preference, from "never" to a fixed schedule.
- The basket is represented by a personal share token.

**Putting tokens to work (optional, opt-in):**

| Option | How it earns | Risk level |
|---|---|---|
| ADA staking | Protocol staking rewards | Lowest. ADA never leaves the user's control |
| Lending (via established Cardano lending protocols) | Interest from borrowers | Medium. Smart-contract and liquidation risk |
| Liquidity provision (via DEXes) | Trading fees | Higher. Smart-contract risk and impermanent loss |

The platform never promises returns. Every option shows its risks before the user opts in.

---

## 7. Phase 3: The Marketplace

A place to discover, research and invest in Cardano projects, like a stock market's company pages.

**Project profiles** show:

- What the project does, in plain language
- The team (public or pseudonymous, with track record)
- On-chain numbers: holders, liquidity, volume and activity
- Audit status and links
- Milestones and delivery history
- **Builder Score** for early-stage projects (Section 8.4)
- Risks

**Listing standards** apply equally to every project, including any project connected to the ADASKET team:

- Minimum liquidity and holder-distribution thresholds
- Audit requirements for projects with smart contracts
- Regular public updates
- Clear disclosure of any relationship with the platform

**Independent risk ratings:** the platform may integrate third-party on-chain risk ratings rather than building its own rating system. **[TBD]**: provider and approach.

**Trading:** the platform does **not** run its own exchange. Trades route through existing Cardano DEXes, so liquidity is available from day one.

---

## 8. Phase 4: Go Public (Milestone-Protected Project Funding)

Builders raise crypto from the community. Investors are protected by escrow that releases funds only as work is delivered.

### 8.1 How it works

1. **A project applies** with its plan, team, budget, milestones and what investors receive in return (for example, project tokens).
2. **The project passes the listing standards** (Section 7).
3. **Investors commit tokens** into a **smart-contract escrow**. The funds go into a locked contract, not to the team.
4. **Funds are released one milestone at a time**, only after the milestone is verified as delivered.
5. **If a milestone is missed** past its deadline, the remaining funds are returned to investors automatically.
6. **Investors receive the project's tokens** according to the published terms.
7. **The platform takes a small fee** on funds successfully released.

### 8.2 Milestone verification

This is the most important trust question in the platform. Candidate models:

| Model | How it works | Trade-off |
|---|---|---|
| Investor vote | Investors in the project vote to approve each milestone | Decentralized, but voter apathy and whale influence |
| Independent reviewers | Pre-agreed reviewers approve each milestone | Expert judgment, but trust in individuals |
| On-chain proof | Milestones tied to verifiable events (contract deployed, transactions live) | Objective, but only works for technical milestones |
| Hybrid | On-chain proof where possible, reviewers plus investor veto otherwise | Balanced, but more complex |

**[TBD]**: chosen model. A hybrid is the current preference.

### 8.3 Staking-backed funding (ISPO option)

A low-risk way to back a project, native to Cardano:

- An investor delegates ADA to the project's stake pool. **The ADA never leaves their wallet.**
- The project receives the staking rewards to fund its work.
- The investor receives project tokens in return.
- The investor can stop at any time. Their principal is never at risk; they only give up staking rewards.

### 8.4 Builder Score (draft)

> **Draft, open for feedback.** Weights, penalties and thresholds will be tuned with community input before launch.

Most projects raising through Go Public won't be finished yet. They may have no revenue and few users. Ranking them by token price or market size would reward hype, not building. The **Builder Score** judges early-stage projects on three questions: **how far along is it, does the team deliver what it promises, and do real people use what exists so far?**

**Formula (score from 0 to 100):**

> **Builder Score = 35% Build Progress + 25% Traction + 20% Delivery Record + 10% Capital Efficiency + 10% Transparency − Penalties**

| Factor | Weight | What it measures | How it's scored (draft) |
|---|---|---|---|
| **Build Progress** | 35% | How close the project is to its finish line | Verified milestones completed ÷ total milestones, weighted by each milestone's share of the budget |
| **Traction** | 25% | Whether real people use what exists | Unique active wallets using the product (testnet or mainnet) over 30 days, plus 90-day growth. Ranked as a percentile against projects at the same stage |
| **Delivery Record** | 20% | Whether the team delivers what it promises | Milestones delivered on time ÷ milestones due. A milestone delivered up to 30 days late earns half credit |
| **Capital Efficiency** | 10% | Progress per unit of funding | Build Progress points per ADA raised so far, ranked as a percentile within the same stage. **[TBD]**: how to score self-funded projects (draft: the stage median) |
| **Transparency** | 10% | How open the project is | Checklist, 20 points each: open-source code · public update in the last 30 days · named or proven team, with team and treasury wallets disclosed · public roadmap with milestones, and a public vesting schedule if the project has a token · audit completed (or not yet required at this stage) |

**Penalties (subtracted after weighting; the score can't go below 0):**

| Event | Penalty (draft) |
|---|---|
| Each missed milestone (last 12 months) | −10 |
| 30 days or more without a public update | −10 |
| Unresolved security incident | −25 |
| Team or treasury tokens sold outside the public vesting schedule | −25 |

**Disqualification** (removed from the board): evidence of fraud, misrepresented milestones, or funds moved in breach of the published terms.

**Ranked by stage.** Projects are compared only with others at the same stage, so a two-month-old project isn't judged against a finished one:

| Stage | Definition |
|---|---|
| **Idea** | Plan and team published; no working product yet |
| **Testnet** | Working product on a Cardano testnet |
| **Early Mainnet** | Live on mainnet, under 12 months |

Projects that have been live on mainnet for over 12 months graduate to the Marketplace's live-project rankings. **[TBD]**: a separate score for mature projects based on usage, revenue and liquidity, plus a **Value Accrual** pillar built from the token health checks in Section 5.3.2 (real yield, holder revenue share, unlock overhang, token utility and insider alignment).

**Rules that protect the score:**

- **Price is not part of the score.** Token price can be shown for information, but it never affects the ranking.
- **No paying for rank.** Projects can't buy a higher score or placement.
- **Same rules for everyone,** including any project connected to the ADASKET team, with that connection clearly disclosed.
- **Anti-gaming:** wallet activity is filtered to exclude wallets funded by the project itself, bot-like patterns and dust transactions. **[TBD]**: exact filters.
- **Public methodology:** the formula, data sources and each project's score breakdown are published, and scores update on a regular schedule. **[TBD]**: weekly or daily.
- **Information, not advice.** A Builder Score is not a recommendation to invest.

**Who is on the board:** every Cardano project that has publicly applied for community funding, such as a Project Catalyst proposal, whether or not it won the vote. Projects that lose a vote stay visible, can be followed, and keep being ranked on what they ship.

**Data sources:** ADASKET's own Cardano indexer (on-chain activity and the project directory in Section 9.5), public code repositories, milestone verification records (Section 8.2), Project Catalyst milestone records where available, and project-submitted information, which is verified before it counts.

**How the score is used:**

- **Marketplace:** shown on every early-stage project's profile (Section 7), with a breakdown of each factor.
- **Go Public:** a minimum Builder Score is required to open a raise. **[TBD]**: threshold.
- **Investors:** a quick, consistent way to compare projects before committing funds to milestone escrow.

### 8.5 Launch condition

Phase 4 launches only once the legal structure in the platform's chosen jurisdiction supports it.

---

## 9. Technical Architecture

### 9.1 On-chain

- **Language:** Aiken, the most widely used Cardano smart-contract language [8].
- **Model:** Cardano's eUTXO model. Contract state lives in discrete UTxOs, not global account balances.
- **Receipt tokens (ADASKET5):** each holder's share of a vault is recorded as a receipt token in their own wallet. Receipts are created only when ADA enters a vault and destroyed when it leaves, always at the vault's fair value, so the number of receipts always matches what the vault holds. A holder can redeem at any time, or sell the receipt on a DEX. Testnet milestone 1 uses a plain Cardano native token; CIP-0113 programmable tokens remain an option if transfer rules are ever needed.
- **Metadata:** CIP-68 for on-chain NAV and vault metadata.
- **Concurrency:** many users acting at once is handled with a **request-and-batch** pattern (users submit requests, batchers settle them in groups) and **several vaults running side by side**, each holding the same basket. A withdrawal normally settles in the next block (about 20 seconds to a minute); on the busiest days, queued withdrawals are grouped so the wait stays within minutes. One set of rebalancing trades serves every holder, which keeps fees and price impact low.

### 9.2 Off-chain

- **Transaction building:** Lucid Evolution or MeshJS.
- **Chain data:** self-operated Ogmios and Kupo (and Oura for event streams). The platform must not depend on any single third-party API. The planned wind-down of Blockfrost shows why.
- **Batchers:** open and permissionless where possible, so anyone can settle pending requests.

### 9.3 Guaranteed exit (escape hatch)

Holders can **withdraw directly from the contract at any time**, without any batcher, server, website or approval from ADASKET. There is no waiting period. This is enforced by the contract itself: a withdrawal needs no one's signature, and it always pays the holder's fair share (Section 10).

### 9.4 Sign-in with your wallet

ADASKET has no accounts in the usual sense. There is no sign-up form, username, password or email login.

1. **Connect:** the user connects a Cardano wallet (for example Lace, Eternl, VESPR or Typhon) through the standard Cardano wallet connection (CIP-30).
2. **Prove ownership:** the wallet asks the user to sign a short, one-time message. This proves they control the wallet.
3. **Enter:** the signature opens a session tied to that wallet address. Next time, the user simply connects and signs again.

The sign-in message:

- **is not a transaction:** it costs no fees and is never sent to the blockchain;
- **cannot move or spend funds;**
- **includes a one-time code and an expiry time**, so a signature can't be reused by someone else.

**What ADASKET stores:** only public on-chain information, such as wallet addresses and their positions in ADASKET's contracts. Optional preferences, such as a project watchlist, are linked to the wallet address.

**What ADASKET never stores:** passwords, recovery phrases, private keys, names, emails or identity documents.

**Updates and news** are shared publicly through the official X account and GitHub. If an optional email list is ever offered, it will be completely separate from access, never required, and never needed to use the platform.

### 9.5 Where project data comes from

ADASKET's indexer collects public information about Cardano projects every day and publishes the result as open data in the GitHub repository. Its code is open source.

| Source | What it adds | How it is read |
|---|---|---|
| Project Catalyst (via Catalyst Explorer) | Every funding application: amounts, status, milestones | Public API |
| cardano.org Apps directory | Apps live on mainnet, 30-day transaction counts | Open-source data files |
| ADAStack | Projects, categories, code repositories | Open-source data file |
| Essential Cardano | Projects by category | Open-source list |
| DefiLlama | Value locked on Cardano | Public API |
| CardanoCube, Built on Cardano | Project descriptions | Only with the site owner's permission |

Records are merged by website and name, then given a stage and a provisional Builder Score. Stages and scores stay marked as **automatic drafts** until a person reviews them. Where no public data exists for a part of the score, that part is left empty rather than guessed.

---

## 10. Security

1. **Testing:** full unit tests and property-based tests in Aiken, covering extreme and adversarial scenarios.
2. **Testnet first:** the whole system runs on the Cardano Preview testnet with testnet ADA before mainnet. (Preview is where Orcfax publishes its test price feeds.)
3. **Independent audit:** an experienced Cardano auditor reviews the smart contracts and the off-chain boundaries. The auditor is booked during development, and the report is published with all critical and high findings fixed.
4. **Guarded launch:** low deposit caps at mainnet launch, raised in steps as stability holds.
5. **Bug bounty** from mainnet launch. **[TBD]**: size and platform.
6. **Oracle safety:** multiple price sources, with an automatic pause if they go stale or diverge.
7. **Pause scope:** emergency pauses can stop deposits and rebalancing but can **never** block withdrawals.
8. **Nothing to steal:** with no password or personal-data database, a breach of ADASKET's servers exposes no logins and no personal information. Funds sit in smart contracts and users' own wallets, not on servers.
9. **Never your recovery phrase:** ADASKET will never ask for a recovery phrase or private key: not on the website, in support, or on social media. Anyone who asks is a scammer.
10. **Enforced by the contracts:** every change to a basket needs ADASKET's signature, and the bigger ones also need approval from independent stake pool operators (Section 12). No ADA can leave a vault unless matching shares are burned, so not even ADASKET's keys can take holders' funds. Withdrawals need no approval and can't be blocked. Each of these rules has its own automated test, published with the code.
11. **Post-quantum plan:** see Section 10.1.

### 10.1 Post-quantum plan

Large quantum computers could one day weaken the signatures Cardano wallets use today (Ed25519), once a key's public half has been revealed by signing. Hashes, which identify addresses and contracts, are far less affected. ADASKET cannot change Cardano's cryptography, so it is built to have no single weak point and to move to stronger keys as soon as Cardano supports them:

1. **Rotatable keys.** ADASKET's signing keys can be replaced through the contract without moving anyone's funds. When Cardano adds post-quantum signatures, ADASKET moves to them.
2. **No single key decides.** ADASKET signs, and independent stake pool operators must approve every bigger action (for example 2 of 3). A broken ADASKET key alone cannot change settings, rebalance or replace keys, and with the approvers' agreement it can be replaced.
3. **Keys cannot take funds.** Even with every ADASKET key, no one can withdraw holders' funds without burning matching shares.
4. **Exit is always open.** Withdrawals need no approval, so holders can leave or move to an upgraded vault at any time.
5. **Keys kept out of sight.** ADASKET's key and the approvers' keys live on hardware wallets, sign rarely and are rotated on a schedule. A key that has never signed has never revealed its public half.
6. **Published response plan.** If Cardano announces a quantum threat or a post-quantum upgrade, ADASKET pauses new deposits (withdrawals stay open), rotates its keys, deploys a new vault version and lets holders move across.

---

## 11. Fees and Sustainability

Sustainability is a design requirement, not an afterthought.

| Fee | Draft | Notes |
|---|---|---|
| Index service fee | **0.25% per year** | Taken from the vault a little at a time, on-chain. The contract caps it at **0.50% per year**; no signature can raise it above that. |
| Deposit and withdrawal fee | **0%** | Joining and leaving are free (Section 11.2) |
| Go Public success fee | **[TBD]** | Charged only on funds actually released to builders |

- **Where the fee goes:** to one public ADASKET treasury address, so anyone can see on-chain how much has been collected.
- **What it pays for:** audits, servers, the batcher, data and development. A yearly public report shows income and spending.
- **For scale:** with ₳1 million in the Index, 0.25% is about ₳2,500 a year; with ₳10 million, about ₳25,000.
- **Changes:** the fee can only change within the cap, with ADASKET's signature and stake pool approvals, and after a 7-day on-chain delay (Section 12).
- Part of the fee may be collected in stablecoins, so platform operations don't depend on ADA's price. **[TBD]**
- The platform will **not** launch its own token at launch. Any future token would be considered only if there is a clear need. The ADASKET5 receipt (Section 9.1) is not a platform token: it only records a holder's share of a vault, is created and destroyed at the vault's fair value, and earns ADASKET nothing.
- Funding sources: a modest, milestone-based Catalyst proposal, plus at least one non-treasury source, plus protocol fees from launch.

### 11.1 Other income (draft)

These may be added once the core product works. Each is optional and listed here so the community can weigh in early.

| Source | How it works | Guardrail |
|---|---|---|
| Project data API | Paid access to ADASKET's merged directory of Cardano projects and Builder Scores, for wallets, funds and researchers | Only data whose source licence allows reuse. The public website stays free to browse. |
| Listing review fee | Go Public projects pay for the review of their team, milestones and escrow terms | Pays for the review only. It never changes a score or a ranking (Section 11.2). |
| ADASKET stake pool | Part of the Index's ADA may be delegated to a pool run by ADASKET | Capped share **[TBD]**, shown on the Index screen. Most stake stays with independent, unsaturated pools (Section 5.5). |

### 11.2 Fee rules: what ADASKET will never do

Making money is what keeps the platform running. Free shared infrastructure without income is fragile (Section 13). Fees must never work against the people using the platform, so these rules apply to every fee, now and later:

1. **The Builder Score is never for sale.** No payment can change a score, a stage or a ranking. If paid placement ever exists, it is labelled as clearly as an advertisement and kept apart from the Scoreboard.
2. **Success fees are paid only on delivery.** ADASKET earns from Go Public only on funds released after milestones are met, never on money that is merely raised.
3. **Every fee is on-chain and shown before signing.** The exact fee appears on screen and in the wallet before a user signs. There are no hidden spreads.
4. **Leaving stays free or close to free.** No fee is designed to keep users from withdrawing. Withdrawing in kind is always available (Section 9.3).
5. **Our own stake pool is capped and disclosed.** ADASKET never moves all of the Index's stake to its own pool. The share and the rewards it earns are public.
6. **No platform token to pump.** ADASKET earns in ADA or stablecoins, not by selling a token of its own. This keeps "price is never part of the score" credible.
7. **Fee changes are announced in advance.** Any change to a fee is published on GitHub and the official channels, takes effect only after a 7-day on-chain delay, can never exceed the cap set in the contract, and never applies to funds already in escrow.

---

## 12. Governance and Upgrades

Draft direction (the control model is built into the testnet contracts):

- **Who is behind ADASKET:** ADASKET is a project of **LAD MEDIA** ([ladmedia.co](https://ladmedia.co)). LAD MEDIA builds the platform; ADASKET is the platform's architecture, design, engineering and brand. LAD MEDIA holds the copyright to the open-source code. Before mainnet, ADASKET is planned to become its own legal entity (for example a Wyoming DAO LLC) that holds the treasury, ADASKET's signing key and the code, with LAD MEDIA as its builder. **[TBD]**

- **ADASKET is the only signer.** One ADASKET key, kept on a hardware wallet, signs every admin action. No one else can start an action.
- **Stake pool operators approve.** Independent Cardano stake pool operators hold approver keys (draft: **3 approvers, 2 needed**). They can't start anything on their own; they approve or decline what ADASKET signs. The contracts check both on-chain, so ADASKET can't skip the approvers and the approvers can't act without ADASKET.

| Action | ADASKET signs | Stake pool approvals |
|---|---|---|
| Withdraw | Not needed (no one's signature is) | Not needed |
| Deposit (settled in batches) | Yes | Not needed |
| Pause deposits and rebalancing | Yes, or anyone showing two prices that disagree | Not needed |
| Cancel a waiting change | Yes | Not needed |
| Create a vault | Yes | Yes |
| Propose a change: approved-token list, fee, treasury, safety limits (then a 7-day wait) | Yes | Yes |
| Apply a change after its 7 days | Anyone | Not needed |
| Rebalance | Yes | Yes |
| End a pause early | Yes | Yes |
| Replace ADASKET's key or an approver | Yes | Yes |

  The actions ADASKET can take alone only protect holders or let ADA in; everything that changes or trades the basket needs the approvers too.
- **Approver rules (draft):** approvers are independent of ADASKET's team; the vault never stakes with an approver's own pool, so no approver has a say over who earns the vault's staking rewards; approvers disclose their holdings (Rule 11); their names, pools and keys are published on the Proof of Vault page; they agree to answer within 48 hours; and any approver can be replaced through the same approval rule. On the testnet, ADASKET holds stand-in approver keys; the stake pool operators join before mainnet. **[TBD]**: which operators, and whether approvers receive a disclosed fee.
- **Timelock:** any parameter change takes effect only after a public delay, so users can exit first. Draft: **7 days** for the service fee and the approved-token list, enforced by the contract.
- **Stake pool choices and deposit caps** are settings changes, so they follow the same rule: ADASKET signs, the approvers approve, and the change waits 7 days. Nothing in a basket moves without ADASKET.
- **What ADASKET can never do:** take a holder's share, move ADA out of a vault without burning matching shares, or block or delay a withdrawal. Withdrawals need no one's approval, so they keep working even if ADASKET is offline.
- **Long term:** move index decisions toward published rules and community oversight.

---

## 13. Market Context

| Metric | Value | Source |
|---|---|---|
| ADA price | ~$0.14 (4 Dec 2026) | [13] |
| Cardano DeFi total value locked | ~$41.5M | [5] |
| Cardano 24h DEX volume | ~$1.6M | [5] |
| Stablecoins on Cardano | ~$59.4M | [5] |
| ADA share of Cardano ecosystem market value | ~88% | [6] |
| ADA staking reward rate | ~2–3% per year | [7] |
| Catalyst 2026 pilot | 12 of 117 projects funded, 2M ADA pool | [1] |

**What this means:** the ecosystem is small and under financial pressure, and the wider crypto market fell sharply in early December 2026. That is both the risk and the opportunity. Builders need new funding paths, and investors need simple, safe ways in. The platform starts small and grows only as liquidity allows.

**Funding on Cardano is vote-gated.** Project Catalyst and treasury withdrawals both decide funding by stake-weighted vote, and treasury withdrawals need two-thirds DRep approval. A project that misses the threshold usually drops out of view until its next proposal. Crowdfunding tools on Cardano exist but are small, and none yet ties funds to delivered milestones at scale. ADASKET offers a **second chance**: every applicant stays on the public Builder Scoreboard (Section 8.4), and Go Public (Section 8) lets the community fund builders directly, through milestone escrow, without waiting for a vote.

---

## 14. Lessons From Earlier Attempts

Several teams have pursued parts of this vision. We respect their work and design around what slowed them down.

| Project | Approach | What we learned |
|---|---|---|
| **MAYZ Protocol** | Decentralized Cardano fund protocol; public testnet with ~2,000 users [9] | Depending on grants for the audit and mainnet launch can stall a working product. **We budget for the audit first and earn fees from day one.** |
| **Blueshift Cardano Index** | Index portfolio on a sidechain-based DEX [10] | Building on infrastructure you don't control is risky. **We build directly on Cardano Layer 1.** |
| **Trakx** | Regulated, custodial crypto index platform; Catalyst-funded Cardano basket [11] | It proved demand for Cardano index products, but in a custodial, institution-focused form. **We are non-custodial and open to everyone.** |
| **Xerberus** | On-chain token risk ratings with planned index vaults [12] | Ratings are valuable; shipping the investment product is the hard part. **We ship one product at a time.** |
| **Blockfrost and TapTools** | Shared Cardano infrastructure, now winding down [3][4] | Free, shared infrastructure without revenue is fragile. **We run our own data stack and charge for value delivered.** |

**Summary of the failure pattern:** asking for too much money for too big a product, then getting stuck before launch.
**Our answer:** ship one small, audited index on Cardano itself, earn a fee from day one, and make it impossible for users to lose access to their funds.

---

## 15. Roadmap

| Milestone | Timing (draft) | Deliverables | Proof | Status (Dec 2026) |
|---|---|---|---|---|
| **M1: Architecture and whitepaper** | Weeks 1–3 | This document, index rulebook, state flows (deposit, rebalance, redeem), fee and NAV maths, governance and escape-hatch design | Public GitHub repo plus walkthrough video | Mostly done: whitepaper, Index rulebook and calculator, control model, app screens |
| **M2: Funding and setup** | Weeks 3–8 | Company formed in the chosen jurisdiction, legal review, funding secured (Catalyst plus a second source), auditor booked | Entity documents, funding confirmations, auditor engagement | Not started |
| **M3: Testnet MVP** | Months 2–4 | Aiken validators, share token, price feeds and oracle logic, batcher, indexer, web app, staking dashboard on the Preview testnet | Open-source repo, live testnet demo, testnet transaction hashes | In progress: contracts stages 1–3 (90 tests passing: ADASKET as signer with stake pool approvals, basket tokens, approved-token list, service fee, two-source price checks, safety pause, rebalancing limits), nightly data indexer and Builder Scoreboard data live |
| **M4: Audit and fixes** | Months 4–5 | Independent audit, all critical and high findings fixed, parameters locked | Published audit report | Not started |
| **M5: Guarded mainnet launch** | Months 5–6 | Cardano Top 5 Index live with low deposit caps and working redemptions | Live contract addresses and real mainnet transactions | Not started |
| **M6: Growth** | Month 6+ | Caps raised against published criteria, wallet and DEX integrations, partner outreach | Targets: **[TBD]** active wallets and **[TBD]** TVL | Not started |
| **Phase 2** | After M6 | Build Your Own Basket | Separate milestone plan | |
| **Phase 3** | After Phase 2 | Marketplace and listing standards | Separate milestone plan | |
| **Phase 4** | After Phase 3 and legal sign-off | Go Public with milestone escrow and the ISPO option | Separate milestone plan | |

---

## 16. Risks

This is not financial advice. Using the platform involves real risk, including total loss.

- **Market risk:** Cardano tokens are volatile and tend to move with ADA. An index of Cardano tokens can lose most of its value.
- **Smart-contract risk:** audits reduce risk but cannot eliminate bugs.
- **Liquidity risk:** thin markets can make rebalancing and large withdrawals costly.
- **Oracle risk:** price feeds can fail or be manipulated. Mitigated by multiple sources and automatic pauses.
- **Project risk:** projects in an index or funded through Go Public can fail or be abandoned.
- **Staking yield risk:** staking rewards vary and are paid in ADA, so their value moves with ADA's price.
- **Regulatory risk:** rules for crypto products differ by country and can change.
- **Operational risk:** batchers or infrastructure can fail. Mitigated by the guaranteed exit (Section 9.3).
- **Cryptography risk (quantum computing):** Cardano signatures (Ed25519) could in future be weakened by large quantum computers. Vault funds are locked by contract rules rather than a single key, ADASKET's key and the approvers' keys can be rotated to post-quantum keys once Cardano supports them, no ADASKET key can withdraw holders' funds, and withdrawals never need approval, so holders can always move to an upgraded vault (Section 10.1). The security of each user's own wallet depends on Cardano's post-quantum roadmap.
- **Key risk:** if ADASKET loses too many of its keys, new deposits and basket changes stop until keys are replaced. Holders' withdrawals are not affected.

---

## 17. Open Questions

Feedback is especially welcome on these:

1. The draft Index thresholds in Section 5.3: usage, liquidity, age and unlock limits
2. The ADA share of the index vault (draft: 40%) and the per-member caps (draft: 10–30%)
3. The token health check multipliers (draft: ×0.8 to ×1.2)
4. Rebalancing frequency (draft: weights every 6 epochs, members every 18 epochs)
5. Stake pool selection policy
6. Milestone verification model for Go Public
7. The service fee (draft: 0.25% per year, capped at 0.50%) and the stablecoin share of fees
8. Which stake pool operators approve, how many approvals are needed, and whether approvers are paid
9. Choice of risk-rating provider for the Marketplace
10. Builder Score weights, penalties and anti-gaming filters
11. A separate score for mature, live projects, including the Value Accrual pillar
12. Which platforms should be on the first Index shortlist (Section 5.3.6)
13. The token track record length (draft: 12 months) and the 7-day delay for approved-token list changes

Open a GitHub Issue to comment, or reach us on X at [@adasket_](https://x.com/adasket_).

---

## 18. Glossary

| Term | Meaning |
|---|---|
| **ADA** | Cardano's native cryptocurrency |
| **Approved-token list** | The on-chain list of tokens a vault may hold; changes wait 7 days |
| **Approver** | A stake pool operator whose key must approve ADASKET's bigger actions on-chain, for example 2 of 3. Approvers can't act on their own |
| **Conflict of interest** | When ADASKET's own people hold or are part of a token, which bars it from every basket |
| **Aiken** | A smart-contract language for Cardano |
| **Builder Score** | ADASKET's 0–100 ranking of early-stage projects by progress, traction, delivery, capital efficiency and transparency |
| **Batcher** | An off-chain service that groups user requests into on-chain transactions |
| **CIP-30** | The standard way Cardano wallets connect to websites and sign messages |
| **DEX** | Decentralized exchange, e.g. Minswap or SundaeSwap |
| **DRep** | Delegated Representative who votes in Cardano governance |
| **Epoch** | Cardano's 5-day accounting period |
| **FDV** | Fully diluted value: token price × total supply, including tokens not yet released |
| **Free float** | Tokens actually circulating and tradable, excluding locked team, investor and treasury tokens |
| **eUTXO** | Cardano's transaction model, where state lives in discrete outputs |
| **In-kind** | Paid or withdrawn as the actual tokens, not converted into ADA |
| **ISPO** | Initial Stake Pool Offering: funding a project with staking rewards |
| **NAV** | Net Asset Value: the value of one ADASKET5 receipt |
| **Receipt token** | A token that records your share of a vault, like a claim ticket; ADASKET5 for the Top 5 Index |
| **Non-custodial** | Users keep control of their funds; no company can take them |
| **Post-quantum** | Cryptography designed to stay secure against quantum computers |
| **Oracle** | A source of outside data, such as prices, for smart contracts |
| **Orcfax** | The Cardano oracle ADASKET uses for token prices |
| **Mainnet ADA** | ADA and tokens on Cardano mainnet |
| **Real yield** | Rewards paid from a platform's actual revenue, as opposed to newly printed tokens |
| **Service fee** | ADASKET's yearly fee on a vault, capped in the contract |
| **Timelock** | A built-in delay before a change takes effect, so users can react first |
| **Treasury address** | ADASKET's public wallet that receives fees |
| **Testnet ADA** | Worthless test ADA and tokens used for development |
| **TVL** | Total Value Locked: the value held in a protocol |
| **Unlock overhang** | Locked tokens due to be released soon, which can push the price down when they reach the market |

---

## 19. References

1. Crypto.news: "Cardano Project Catalyst selects 12 projects for 2 million ADA pilot fund" (2026)
2. CoinDesk: "Cardano builder seeks smaller funding slice of $46.8 million for scaling and Bitcoin DeFi" (April 2026)
3. Blockfrost: closure announcement; IO Momentum: Blockfrost community transition proposal (2026)
4. The Block: "Cardano's Charles Hoskinson warns of 'wave of failures' after TapTools wind-down" (June 2026); Cointelegraph: TapTools wind-down and JPG Store closure (June 2026)
5. DefiLlama: Cardano chain overview (as of 21 November 2026), https://defillama.com/chain/cardano
6. Sharpe Terminal: Cardano ecosystem chain tracker (2026)
7. StakingRewards: Cardano overview; cryptoticker.io analysis of Cardano staking yield (October 2026)
8. Cardano Foundation developer survey, via CoinStats ecosystem map (2026)
9. Project Catalyst: MAYZ Fund 13 proposal; MAYZ whitepaper v2
10. Blueshift: "The Cardano Index is Launched on the Blueshift DEX" (2022)
11. Project Catalyst: Trakx Fund 12 proposal, "Add a Cardano Native Tokens basket on the leading platform for crypto-index trading"
12. Xerberus documentation; CoinGecko: Xerberus (XER)
13. CoinGlass and Investing.com: Cardano (ADA) price, 4 December 2026

> Figures are point-in-time snapshots and will be updated before each release of this document.

---

*ADASKET Whitepaper. Draft v0.8. Subject to change.*

*Official channels: Website [adasket.net](https://adasket.net) · X [@adasket_](https://x.com/adasket_) · GitHub [Andrew1531/adasket](https://github.com/Andrew1531/adasket). Anything claiming to be ADASKET elsewhere is not official.*
