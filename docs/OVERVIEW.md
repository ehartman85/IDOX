# IDOX Overview

**IDOX** (**I**nvestment into **D**reams and **O**pportunity — where **X** is **Experience**) is a universal, rule-locked funding and verification engine built on **Gno.land**.

---

## 1. What Is IDOX?

Normally, funding a startup, paying out a grant, or enforcing a service agreement relies on middlemen, slow multisig bottlenecks, or someone in a back office deciding when to release money. IDOX replaces discretionary gatekeeping with deterministic smart contracts.

**Anything that runs on a contract—whether it is a startup raise, a software bounty, a vendor agreement, or a credit facility—can plug into the IDOX engine.** Funds sit in a **Protected Project Account** or **Shared Funding Pool** and unlock step-by-step only when two conditions are met:

1. **Proof of Work:** The deliverable, KPI, or milestone was actually completed.
2. **Proof of Qualification:** The person or team doing the work holds an active **Verified Badge** for that role.

An **Automated Proof Checker** (an off-chain AI auditor) handles reviewing submitted evidence, while hard-coded **Built-In Safety Rules** on the blockchain ensure neither the AI nor any single actor can break the rules or drain the account.

---

## 2. Moving Humans from Bank-Dependent to Sovereign DeFi

Traditional finance traps everyday people on both sides of the table: founders, borrowers, and builders face high overhead, opaque credit scores, and slow manual approvals, while everyday supporters are locked out of funding startups and real-world projects unless they are accredited institutions or venture funds.

IDOX bridges that gap by keeping the experience **familiar on the surface and sovereign underneath**—approachable tools on the outside, open DeFi rails underneath:

* **Direct, Community-Powered Funding (No Bank Gatekeepers):** Through **Shared Funding Pools**, everyday supporters can pool capital to back a startup, grant, bounty, or credit facility directly—earning transparent, pro-rata returns or protocol revenue without a bank or broker taking a cut in the middle.
* **Choice of Risk & Return:** In structured pools, supporters pick their lane—**Priority (Senior)** tiers for steadier, lower-risk returns or **Growth (Junior)** tiers for higher yield in exchange for absorbing first-loss risk.
* **Faster Pay & Portable Reputation:** Builders and operators don't wait weeks for manual approvals or start from zero on every new platform. Every verified milestone builds a permanent, portable on-chain track record that lowers cash holdbacks (retainage) and unlocks better terms over time.
* **Privacy Without Blind Trust:** Sensitive personal documents stay off the public blockchain. Users prove their qualifications publicly via non-transferable badges while keeping underlying records private behind hash verification and pay-per-request access.

---

## 3. Core Concepts at a Glance

> For the complete User-Facing vs. Developer Backend translation table, see [`GLOSSARY.md`](GLOSSARY.md).

| Everyday Term | Backend / On-Chain Name | How It Works |
| :--- | :--- | :--- |
| **Protected Project Account** | `ProjectVault` (`idox` realm) | A project budget locked in code that unlocks step-by-step only as work is verified. |
| **Milestone Step** | `Tranche` / `Milestone` | A funded stage of a contract or roadmap with its own payout cap and required badge. |
| **Built-In Safety Rules** | `GuardrailPolicy` | Hard limits enforced by the blockchain: max single payout, rolling 24-hour spend cap (~43,200 blocks), wait time between payouts, and an instant **Pause Switch**. |
| **Verified Badge** | Soulbound GRC721 (`idox_creds`) | A personal, non-transferable role or qualification badge tied to a wallet, with expiration and instant revocation. |
| **Automated Proof Checker** | `idox-agent` (`AIAuditAndRelease`) | A lightweight off-chain Go program that checks uploaded proof (capped at 5 MB on IPFS) with an AI model and proposes payout if everything passes. |
| **Shared Funding Pool** | `DeFi-Lite` & `idox_pools` | Multi-supporter pools with pro-rata yield accounting, Priority/Growth risk tiers, locked `CoreTerms`, and bounded scope changes (`ChangeOrder`) drawn from a 10%–15% Reserve Buffer. |
| **Permanent Asset History** | `idox_appraisal` (`AssetID`) | A transferable timeline of verified work, audits, and deliverables anchored to any project, program, or asset ID. |
| **Gated Rooms** | `idox_rooms` (`p/.../rooms`) | Public community boards and end-to-end encrypted private project chats gated by active badges—revoking a badge cuts off access immediately. |
| **Ecosystem Tokens** | `$IDOX` & `$COV` | `$IDOX` (100M cap, deflationary burn) powers fee rebates, retainage reductions (10% down to 2%), and pool incentives; `$COV` (7M cap) is burn-minted from AtomOne `$ATONE` burns (streaming 2/3 to `$IDOX` holders, 1/3 to burners). |
