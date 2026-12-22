# IDOX Overview

**IDOX** (**Investment into Dreams and Opportunity Experience**) is a rule-locked milestone funding, verification, and AI guardrail engine built on **Gno.land**.

---

## 1. What Is IDOX?

Coordinating open-source grants, milestone bounties, or autonomous AI budgets usually forces a trade-off between slow manual approvals and giving too much unilateral trust to one operator. IDOX replaces discretionary gatekeeping with deterministic Gno smart contracts.

Funds sit inside a **Protected Project Account** and unlock step-by-step only when two conditions pass:

1. **Proof of Completed Work:** The deliverable or milestone proof is submitted and verified.
2. **Proof of Qualification:** The contributor holds an active, non-transferable **Verified Badge** matching that milestone's requirement.

An **Automated Proof Checker** (`idox-agent`) evaluates submitted evidence off-chain, while hard-coded **Built-In Safety Rules** on Gno.land ensure neither an AI agent nor any single operator can exceed spending caps or bypass the pause switch.

---

## 2. Familiar on the Surface, Sovereign Underneath

* **Transparent Milestone Funding:** Sponsors, DAOs, and communities lock GNOT budgets into clear milestone steps—already-approved steps stay paid, while canceled projects safely refund unreleased funds.
* **Deterministic AI Safety Firewalls:** Hard-coded single-payout caps, rolling 24-hour spend limits, cooldown timers, and an instant Pause Switch protect treasuries at the VM level.
* **Portable, Privacy-Preserving Reputation:** Sensitive documents stay off-chain behind hash verification; contributors carry non-transferable role badges and an auditable history of completed milestones.
* **Zero-Middleware Architecture:** Every portal reads live state directly from Gno.land JSON-RPC (`abci_query`) and stays fully inspectable on native Gnoweb.

---

## 3. Core Concepts at a Glance

> For the complete User-Facing vs. Developer Backend translation table, see [`GLOSSARY.md`](GLOSSARY.md).

| Everyday Term | Backend / On-Chain Name | How It Works |
| :--- | :--- | :--- |
| **Protected Project Account** | `ProjectVault` (`idox`) | A milestone budget locked in code that unlocks step-by-step as work is verified. |
| **Milestone Step** | `Milestone` | A funded project stage with its own payout amount and required role badge. |
| **Built-In Safety Rules** | `GuardrailPolicy` (`p/.../guard`) | Hard on-chain limits: max single payout, rolling 24-hour spend cap, cooldown period, and instant Pause Switch. |
| **Verified Badge** | Soulbound GRC721 (`idox_creds`) | A non-transferable role or qualification badge tied to a wallet, with expiration and instant revocation. |
| **Automated Proof Checker** | `idox-agent` (`AIAuditAndRelease`) | Zero-dependency Go daemon that verifies proof (5 MB IPFS cap) behind a local spend firewall. |
| **Gated Rooms** | `p/.../rooms` & `idox_rooms` | Public community boards and end-to-end encrypted private project threads gated by active badges. |
| **Community Governance & Shared Wallets** | `p/.../dao`, `dao_station`, `multisig` | Proposals with quorum/timelocks, on-demand M-of-N shared wallets, and guarded treasury execution. |
| **AI Assistant Bridge** | `idox-mcp` | Zero-key MCP server for reading chain state and staging unsigned `MsgCall` payloads for human wallet sign-off. |
