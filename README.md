# Idox

**AI-Guarded Real-World Asset (RWA) Milestone Escrow & Verifiable Trade Credential Protocol on Gno.land**

The name is literal: in real-world contracting and asset development, anonymity breaks trust—you have to put your identity and licenses on the line to get paid. **Idox** turns voluntary, verifiable on-chain credentials into the key that unlocks automated, AI-audited milestone payouts.

---

## Live Testnet Deployment (Onyx `onyx-1`)
* **Realm Path:** `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox`
* **Live Dashboard:** https://onyx.testnets.gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox
* **Seeded Vault #1:** https://onyx.testnets.gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox:vault/1
* **Agent Feed:** https://onyx.testnets.gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox:agent/pending

---

## The Problem

Managing real-world project draws (property rehabs, construction tranches, or technical deliverables) requires verifying two things:
1. **Proof of Work:** The milestone deliverable was actually completed.
2. **Proof of Qualification:** The contractor performing the work holds the required trade credentials.

Giving an autonomous AI agent a wallet to audit submissions and release funds solves the manual bottleneck, but introduces a critical risk: an LLM can hallucinate, get prompt-injected, or drain a treasury.

---

## Architecture

Idox splits the workflow cleanly between a **deterministic Gno smart contract (realm)** and an **off-chain multimodal AI auditor**, interlocking **Social**, **DeFi/RWA**, and **AI** primitives in one architecture:

```text
+-------------------------------------------------------------------------+
|                       Gno.land Realm (r/edwin/idox)                     |
|                                                                         |
|  [Social Layer]            [DeFi / RWA Layer]       [AI Guardrails]     |
|  BuilderProfile            ProjectVault             GuardrailPolicy     |
|  - Trade Badges            - Multi-Tranche Escrow   - MaxSinglePayout   |
|    (gc_license, etc.)      - BankerTypeOriginSend   - DailySpendLimit   |
|  - Completed Tasks         - BankerTypeRealmSend    - CooldownBlocks    |
|  - Reputation Score        - Proof Hashes (IPFS)    - RequireBadgeMatch |
|                                                     - Paused Breaker    |
|                                                                         |
|  Render() UI:  /  |  :vault/{id}  |  :builder/{addr}  |  :audits        |
|  Agent Feed:   :agent/pending  (POLICY| and ITEM| structured lines)     |
+-----------------------------------+-------------------------------------+
                                    ^
                     abci_query     |     gnokey maketx call
                   (:agent/pending) |     (AIAuditAndRelease)
                                    v
+-------------------------------------------------------------------------+
|                   Off-Chain Go Auditor (idox-agent)                     |
|                                                                         |
|  1. Polls /status & :agent/pending                                      |
|  2. Mirrors on-chain guardrails locally before spending gas             |
|  3. Fetches IPFS inspection JSON & photos (5 MB bounded fetch)          |
|  4. Evaluates proof via Multimodal LLM (Gemini / OpenAI / Ollama)       |
|  5. Fail-closed confidence check -> signs tx with 160-char audit note   |
+-------------------------------------------------------------------------+
```

### Core Layers
* **Verifiable Trade Credentials (Social Layer):** Builders hold on-chain profiles (`BuilderProfile`) with non-transferable trade badges (`gc_license`, `electrical_master`, etc.), tracking completed milestones, verified earnings, and reputation scores.
* **Milestone Escrow Vaults (DeFi / RWA Layer):** Project sponsors lock `ugnot` into multi-tranche escrow vaults (`ProjectVault`). Each tranche defines a payout allocation, a required trade badge, and a proof-of-work hash (`ipfs://<cid>` or SHA-256).
* **Deterministic AI Guardrails (AI Layer):** The off-chain Go auditor evaluates submitted proofs and proposes `AIAuditAndRelease` transactions. The Gno realm enforces hard on-chain boundaries that deterministically revert unauthorized or out-of-policy releases.

---

## What’s Built (v1)

| Component | Path | Capabilities |
| :--- | :--- | :--- |
| **Gno 0.9 Realm** | `~/projects/idox` | Persistent `avl.Tree` state, `seqid` vault indexing, `BankerTypeOriginSend` + `IsUserCall()` deposit guards, `BankerTypeRealmSend` payouts, and `CreateVaultCSV` for CLI/`$help` multi-milestone funding. |
| **Zero-Frontend Native UI** | `render.gno` | Full Markdown dashboards served directly via Gno's `Render()` (`/`, `:vault/{id}`, `:builder/{addr}`, `:audits`) with GNOT formatting, escrow & 24h spend progress bars, live `✓`/`✗` badge gates, clickable IPFS links, and pre-filled `$help` action links. |
| **Machine-Readable Agent Feed** | `agent_feed.gno` | Dedicated `:agent/pending` route emitting structured `POLICY|` and `ITEM|` lines for clean `abci_query` polling without scraping Markdown. |
| **Guardrail Test Suite** | `vault_test.gno` | End-to-end tests proving valid payouts plus deterministic panics on `MaxSinglePayout`, rolling 24h `DailySpendLimit`, `CooldownBlocks`, missing badges, emergency `Paused` kill-switch, and unauthorized callers. |
| **Off-Chain Go Auditor Daemon** | `~/projects/idox-agent` | Zero-dependency Go poller & `gnokey` signer with an OpenAI-compatible HTTP `LLMAuditor` (Gemini, OpenAI, OpenRouter, or local Ollama), 5 MB bounded IPFS fetch, nested photo loading, fail-closed confidence checks, and 160-char on-chain audit notes. |

---

## Agent & Harness Compatibility (Gnosh.ai & `gno-mcp`)

Idox's on-chain realm (`gno.land/r/edwin/idox`) has **zero external AI dependencies** and is **harness-agnostic**. All spending caps, cooldowns, and trade-badge checks are enforced deterministically on-chain regardless of which off-chain agent signs `AIAuditAndRelease`:

* **`idox-agent` (Included Go Daemon):** Built for unattended, 24/7 background auditing—polls `:agent/pending` via `abci_query`, fetches IPFS inspection payloads (5 MB cap), evaluates proofs with any OpenAI-compatible multimodal LLM (Gemini, OpenAI, or local Ollama), and enforces local pre-flight guardrails before spending gas.
* **Gnosh.ai & `gno-mcp` Native:** Because `Render()` serves clean Markdown dashboards (`/`, `:vault/{id}`, `:builder/{addr}`, `:audits`) alongside the structured `:agent/pending` feed, **Gnosh.ai** agents and **`gno-mcp`** assistants (Claude, Cursor, Gemini CLI) can inspect pending vaults, verify builder credentials, and submit or test guardrail-bounded `AIAuditAndRelease` transactions without custom glue code.

---

## Security Model

Idox separates **execution security** (protecting escrowed capital from AI errors or unauthorized draws) from **credit & governance security** (protecting pooled lenders against project default).

### v1: Deterministic Execution Security (Live)
The Gno realm never blindly trusts the off-chain AI auditor. Even if the LLM hallucinates, gets prompt-injected, or its signing key is compromised, the smart contract deterministically reverts any transaction that violates hard on-chain boundaries:

* **Hard Spend Ceilings:** `MaxSinglePayout` caps any individual draw, and a rolling 24-hour `DailySpendLimit` (~43,200 blocks) limits total daily outflow.
* **Rate Limiting & Emergency Stop:** `CooldownBlocks` prevents rapid-fire consecutive releases, and a `Paused` circuit breaker halts all AI payouts immediately.
* **Strict Credential Gating:** With `RequireBadgeMatch` enabled, payouts deterministically revert unless the assigned contractor holds the exact non-transferable trade badge required for that tranche (e.g., `gc_license`, `electrical_master`).
* **Gno 0.9 Banker Isolation:** Escrow deposits use message-scoped, unpersistable `BankerTypeOriginSend` (restricted to `IsUserCall()`), preventing phantom deposits from intermediate realms, while disbursements execute via `BankerTypeRealmSend` only after all guardrails pass.
* **Fail-Closed Off-Chain Auditor:** The Go daemon mirrors all on-chain guardrails locally before signing, caps IPFS proof fetches at 5 MB, and rejects proofs below its confidence threshold.

---

## Quick Start (Local `gnodev`)

### 1. Start the Local Gno Chain & Web UI
```bash
cd ~/projects/idox
gnodev
```
Open the live dashboard in your browser:
* **Main Dashboard:** `[http://127.0.0.1:8888/r/edwin/idox](http://127.0.0.1:8888/r/edwin/idox)`
* **Agent Feed:** `[http://127.0.0.1:8888/r/edwin/idox:agent/pending](http://127.0.0.1:8888/r/edwin/idox:agent/pending)`
* **Interactive Call Explorer:** `[http://127.0.0.1:8888/r/edwin/idox$help](http://127.0.0.1:8888/r/edwin/idox$help)`

### 2. Run the Realm Test Suite & Seed a Sample Vault
In a second terminal:
```bash
cd ~/projects/idox
gno test -v .
./seed_local.sh
```

### 3. Build & Run the Off-Chain AI Auditor Daemon
In a third terminal:
```bash
cd ~/projects/idox-agent
go test -v ./...
go build -o idox-agent .

read -r -s -p "Enter devadmin password: " GNOKEY_PASS && echo ""
GNOKEY_PASS="$GNOKEY_PASS" ./idox-agent -verbose
```
*(Use `-once` for a single diagnostic pass or `-auditor=llm` with your OpenAI/Gemini/Ollama endpoint for live multimodal IPFS inspection.)*

---

## v2 Roadmap: DeFi Lending, Change Orders & Scalable Yield

v1 proves the core **AI-guarded RWA escrow + verifiable trade credential** engine using single-sponsor funding. **v2** extends `ProjectVault` into a scalable real-world construction credit market that aligns lenders, borrowers, and contractors without relying on volatile DeFi yield farming.

### Unit Economics: Splitting the Real-World Spread
Traditional hard money loans cost borrowers **13%–17% all-in** (9%–13% interest + 2–3 origination points + manual draw inspection fees and 7–14 day delays). By automating draw verification and eliminating broker overhead, Idox splits those savings across all three participants:

| Participant | Traditional Hard Money | Idox v2 Pool |
| :--- | :--- | :--- |
| **Lender (LP)** | Locked out unless institutional, or earns ~3.5% in T-bills | **8%–11% APY** backed by milestone-verified RWA collateral |
| **Borrower (Sponsor)** | Pays 13%–17% all-in + 7–14 day draw delays | Pays **10%–12% all-in** with near-instant AI draw releases and automated contractor oversight |
| **Contractor** | Chases Net-30 invoices and waits on bank inspectors | **Same-day payout** + **1%–2% first-pass completion bonus** + lower retainage as `ReputationScore` grows |

### Change-Order Discipline (Contingency Sleeve)
Real-world rehabs always encounter surprises. Rather than stalling the project or letting contractors silently erode lender LTV, every v2 vault enforces a structured change-order flow:

1. **Mandatory 10%–15% Contingency Reserve:** Underwritten and locked alongside the base milestone schedule at vault creation.
2. **Dual-Sign Change Orders (`RequestChangeOrder` -> `ApproveChangeOrder`):** The contractor submits scope deltas and IPFS invoice/photo proof; the AI auditor sanity-checks pricing and evidence, and the **Borrower must co-sign** before a new tranche is appended from the contingency reserve.
3. **Hard LTV Ceiling:** Any overage beyond the contingency reserve must be funded out-of-pocket by the borrower (or an explicit top-up tranche), protecting lender loan-to-value ratios.
4. **Unused Contingency Rebate:** Unspent contingency credits directly back to the borrower's payoff balance, incentivizing tight cost control.

### Sustainable Capital Efficiency & Risk Tranching
Escrowed construction draws are hard payment obligations—deploying undrawn funds into volatile crypto LP positions risks insolvency when a contractor finishes a milestone. Idox scales yields safely through three institutional mechanisms:

* **Cash-Equivalent Idle Float:** Undrawn milestone reserves sit in ultra-liquid, cash-equivalent yield (e.g., tokenized U.S. Treasuries) so draws are always 100% liquid, while float yield subsidizes contractor bonuses and a protocol default reserve.
* **Staggered Master Credit Pools:** Pooling lender capital across 20–50 staggered rehabs keeps **80%–90% of capital actively deployed** earning real-world draw interest as completed projects pay off and fund new tranches.
* **Opt-In Senior / Junior ("Accelerator") Tranches:**
  * **Senior Tranche (80%–85% of pool):** Targets **8%–9% APY**, shielded by borrower first-loss equity and the Junior Tranche.
  * **Junior Tranche (15%–20% of pool):** Explicitly absorbs first-loss and bridge/contingency risk in exchange for **14%–18% APY** plus a share of origination points.

### v2 Credit & Governance Security Upgrades
Before opening vaults to third-party lender capital, v2 layers four credit protections on top of v1's execution guardrails:

1. **Immutable Per-Vault Terms:** Guardrail caps and required badges are snapshotted onto each `ProjectVault` at creation so global admin policy updates cannot weaken an active loan.
2. **First-Loss Sponsor Equity & Reputation-Tiered Retainage:** Sponsors lock a 15%–20% first-loss equity buffer, paired with contractor retainage (10% baseline, dropping to 5% for high-reputation builders) released only upon final sign-off.
3. **Challenge / Dispute Timelock:** A short dispute window (e.g., 24 hours) allows sponsors or a lender quorum to freeze a contested AI approval before funds move.
4. **Decentralized Governance & Legal Anchoring:** Migrating `adminAddr` (`IssueBadge` and policy updates) to a multi-sig or trade-guild DAO, while anchoring hashes of recorded off-chain liens and promissory notes alongside doxxed contractor credentials for enforceable legal recourse.

### Deferred Implementation Note: PayGate x402 Gateway (`x402-gateway`)
Both `idox_creds` (`X402Slug` + `DossierHash`) and `idox_appraisal` (`X402Slug` + `ParcelHash`) already expose on-chain hooks for selective disclosure of off-chain PII (trade licenses, COIs, deeds, and appraisal packets). The companion HTTP gateway (`x402-gateway`) is intentionally deferred to post-v2 rollout and will follow **Option A (Read-Only Dossier Gating)** for minimal attack surface:
* **Cross-Chain Settlement Without USDC on Gno.land:** PayGate x402 settles USDC micropayments on Circle's Arc chain (chain ID `5042`) via EIP-3009 and Circle Facilitator Service, then proxies verified requests with an `X-Payment-Receipt` hash to the read-only Go upstream.
* **Zero Write/Mint Keys on Gateway:** The gateway only reads on-chain state from Gno.land (`idox_creds`, `idox_appraisal`, `idox_pools`), deduplicates `X-Payment-Receipt` hashes to block replays, and serves hash-verified off-chain dossiers. All escrow principal, credentials, and guardrails remain strictly governed on Gno.land.
* **Testing Path:** Verify locally first using Go `httptest` mocks (`402` challenge, receipt replay rejection, and live `gnodev` realm reads) before exposing behind PayGate `/api/x402/<slug>` on Arc.
