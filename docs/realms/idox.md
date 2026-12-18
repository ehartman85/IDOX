# Realm Spec: `idox` (Protected Project Accounts & Shared Funding Pools)

- **On-Chain Path:** `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox`
- **Status:** `LIVE (gnoland-1 Mainnet)` · `LIVE (onyx-1 as idox_v2)`
- **Owner Portals:** `idox.studio` (Hub) · `grants.idox.studio` (Grants) · `launchpad.idox.studio` (Pools)
- **Source Folder:** `ehartman85/IDOX/realm/`

---

## 1. Plain-English Purpose (For Everyday Users)
`idox` is a **Protected Project Account** for step-by-step work and shared funding. A client or sponsor sets up a project budget broken into clear steps, and money stays safely locked until each step is completed and verified.

When a builder finishes a step and uploads proof, an **Automated Proof Checker** reviews the work and releases that step's payout automatically—**but only if every Built-In Safety Rule passes** (the builder holds the right verified badge, the payout is under the single-release limit, the 24-hour spending cap isn't exceeded, the wait time between payouts has passed, and the Pause Switch is off).

It also includes **Shared Funding Pools**, where multiple supporters can chip in to fund a project or grant together and share the return when it repays.

---

## 2. What Is Built & Verified (Live on Mainnet)

### Everyday Actions (Write Functions)
| User Action | On-Chain Function | Who Can Call It |
| :--- | :--- | :--- |
| **Open a Protected Project Account** | `CreateVault` / `CreateVaultCSV` | Anyone (attaches GNOT budget) |
| **Submit Proof of Completed Step** | `SubmitProof` | Assigned builder only |
| **Verify & Release Step Payout** | `AIAuditAndRelease` | Authorized proof checker (`agentAddr`) only |
| **Request Re-Submission (Reject Step)** | `RejectMilestone` | Authorized proof checker or admin |
| **Reassign Builder / Cancel & Refund** | `SwapContractor`, `CancelVault` | Project sponsor / admin (safe CEI refund of unreleased funds) |
| **Issue Built-In Verified Badge (v1)** | `IssueBadge` | Admin (`adminAddr`) only |
| **Update Spending Limits / Pause Switch** | `SetGuardrailPolicy` | Admin (`adminAddr`) only |
| **Shared Funding Pools** | `CreateDeFiPool`, `FundDeFiPool`, `RepayDeFiPool`, `ClaimDeFiYield` | Open to any user (`DAO_BOUNTY`, `AI_TREASURY`, `DEFI_CREDIT`) |

### Live Read Routes (Web Portals, Gnoweb & AI Assistants)
- **Built-In Web Views (`Render`):** `/` (home), `:vault/{id}` (project steps), `:builder/{addr}` (builder history), `:audits` (activity log), `:defi` (shared pools)
- **Structured Proof-Checker Feed:** `:agent/pending` (`POLICY|` and `ITEM|` lines polled by `idox-agent`)
- **Frontend JSON API (`json_routes.gno`):** `:json/policy`, `:json/vaults`, `:json/vault/{id}`, `:json/builder/{addr}`, `:json/audits`, `:json/defi`

### Built-In Safety Rules Enforced Automatically
- **Per-Payout Cap (`MaxSinglePayout`):** Blocks any single release above the set maximum.
- **24-Hour Spend Cap (`DailySpendLimit`):** Caps total payouts across a rolling ~24-hour window (~43,200 blocks).
- **Wait Period (`CooldownBlocks`):** Prevents back-to-back rapid releases.
- **Badge Check (`RequireBadgeMatch`):** Blocks payout if the builder lacks the required badge for that step.
- **Pause Switch (`Paused`):** Instantly freezes all automated payouts if anything looks wrong.
- **Deposit & Refund Safety:** Enforces `BankerTypeOriginSend` (`IsUserCall()`) on deposits, `BankerTypeRealmSend` on payouts, and Checks-Effects-Interactions (CEI) refunds on `CancelVault`. Off-chain proof fetches are capped at **5 MB** in `idox-agent`.

---

## 3. Remaining Work (Strict Checklist)
- [ ] **Plain-English UI Pass on `idox.studio`:** Replace "Escrow / Guardrails / Tranches / ugnot" copy and pre-filled dev inputs with "Protected Project Account / Safety Rules / Milestone Steps / GNOT".
- [ ] **Clear "Why Waiting" Status Pills:** When a step is paused or missing a badge, show a one-line plain-English reason on the project card.
- [ ] **Seed 1 Clean Public Demo Project on `gnoland-1`:** So first-time visitors see a realistic, non-dev example right away.

---

## 4. Scope Lock — Do Not Build Into `idox`
Keep `idox` focused, audited, and lightweight. **Do not add** any of the following here—they already have dedicated realms:
- **No Senior/Junior tranches, change orders, or 3-of-3 contract drafts** -> handled in `idox_pools`.
- **No expiring/revocable cross-realm Soulbound NFTs** -> handled in `idox_creds`.
- **No permanent property/asset work timelines** -> handled in `idox_appraisal`.
- **No community voting or shared council wallets** -> handled in `dao_station` / `multisig`.
- **No token emissions or `x402` paywalls** -> deferred to `tokens/` and post-v2 `x402-gateway`.
