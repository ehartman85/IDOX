# Idox

**AI-Guarded Multi-Vertical Credit, Verifiable Credential & Real-World Asset (RWA) Lending Protocol on Gno.land**

**ELi5:** On the internet, people usually hide behind fake names—but in the real world, nobody lends you money or hires you for a big job unless you prove who you are. With Idox ("I dox"), you voluntarily verify your real licenses and track record on-chain, and a rule-locked smart vault pays you out step-by-step as an AI checks your work—without giving the AI or any middleman power to break the rules.

---

## Why It's Called "Idox"

In real-world commerce and credit, anonymity breaks trust—you have to put your identity, licenses, and track record on the line to get paid. **Idox** turns voluntary, verifiable on-chain credentials into the key that unlocks automated, AI-audited milestone payouts, while keeping sensitive personal documents gated off-chain rather than dumped in plaintext on a public ledger.

---

## The Problem

Managing staged real-world credit draws (construction rehabs, equipment/fleet financing, clean-energy installs, purchase-order trade finance, or commercial service retainers) requires verifying two things:
1. **Proof of Work:** The milestone deliverable was actually completed.
2. **Proof of Qualification:** The operator or contractor performing the work holds the required credentials.

Giving an autonomous AI agent a wallet to audit submissions and release funds solves the manual bottleneck, but introduces a critical risk: an LLM can hallucinate, get prompt-injected, or drain a treasury. More broadly, legacy loan and credit systems rely on backroom discretion, gatekeeping, and uneven access. Idox replaces discretionary gatekeeping with deterministic on-chain rules, verifiable credentials, and transparent parameters—starting with construction and expanding across all forms of loan and credit.

---

## Live Testnet Deployment (Onyx `onyx-1`)

- **Core Escrow Realm (`idox`):** `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox` ([Explorer](https://onyx.testnets.gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox))
- **Token Realms (`idox_token_v2` / `cov_token_v3`):** Deployed & verified on `onyx-1` (`tokens/` holds the updated `100M IDOX` & `7M COV` decaying-curve realms ready for next deployment)

---

## Architecture

Idox splits execution cleanly between **deterministic Gno smart contracts (realms)** and **off-chain verification/audit services**, generalizing milestone-gated credit across any asset class (`AssetID` — parcel APN, equipment VIN/serial, PO hash, or project ID):

```text
+-------------------------------------------------------------------------+
|                  Gno.land Realms (Gno 0.9 / gnowork)                    |
|                                                                         |
|  [idox]                    [idox_creds]               [idox_pools]      |
|  - ProjectVault & draws    - Multi-domain Soulbound   - CoreTerms       |
|  - GuardrailPolicy         - Expiration/revocation    - Senior/Junior   |
|  - :agent/pending feed     - Cross-realm checks       - Change orders   |
|                                                       - $IDOX perks     |
|                                                                         |
|  [idox_appraisal]          [idox_token & cov_token]   [Render() UI]     |
|  - Asset/Location history  - 100M $IDOX (vest + burn) - Markdown views  |
|  - Transfer at closing     - 7M $COV (decaying curve) - Machine feeds   |
+-----------------------------------+-------------------------------------+
                                    ^
                     abci_query     |     gnokey maketx call
                   (:agent/pending) |     (AIAuditAndRelease / pool calls)
                                    v
+-------------------------------------------------------------------------+
|                   Off-Chain Go Auditor (idox-agent)                     |
|                                                                         |
|  1. Polls /status & :agent/pending                                      |
|  2. Mirrors on-chain guardrails locally before spending gas             |
|  3. Fetches IPFS inspection JSON & photos (5 MB bounded fetch)          |
|  4. Evaluates proof via Multimodal LLM (Gemini / OpenAI / Ollama)       |
|  5. Fail-closed confidence check -> signs tx with 160-char audit note   |
+-------------------------------------------------------------------------+cat << 'EOF' > ~/projects/idox/README.md
# Idox

**AI-Guarded Multi-Vertical Credit, Verifiable Credential & Real-World Asset (RWA) Lending Protocol on Gno.land**

**ELi5:** On the internet, people usually hide behind fake names—but in the real world, nobody lends you money or hires you for a big job unless you prove who you are. With Idox ("I dox"), you voluntarily verify your real licenses and track record on-chain, and a rule-locked smart vault pays you out step-by-step as an AI checks your work—without giving the AI or any middleman power to break the rules.

---

## Why It's Called "Idox"

In real-world commerce and credit, anonymity breaks trust—you have to put your identity, licenses, and track record on the line to get paid. **Idox** turns voluntary, verifiable on-chain credentials into the key that unlocks automated, AI-audited milestone payouts, while keeping sensitive personal documents gated off-chain rather than dumped in plaintext on a public ledger.

---

## The Problem

Managing staged real-world credit draws (construction rehabs, equipment/fleet financing, clean-energy installs, purchase-order trade finance, or commercial service retainers) requires verifying two things:
1. **Proof of Work:** The milestone deliverable was actually completed.
2. **Proof of Qualification:** The operator or contractor performing the work holds the required credentials.

Giving an autonomous AI agent a wallet to audit submissions and release funds solves the manual bottleneck, but introduces a critical risk: an LLM can hallucinate, get prompt-injected, or drain a treasury. More broadly, legacy loan and credit systems rely on backroom discretion, gatekeeping, and uneven access. Idox replaces discretionary gatekeeping with deterministic on-chain rules, verifiable credentials, and transparent parameters—starting with construction and expanding across all forms of loan and credit.

---

## Live Testnet Deployment (Onyx `onyx-1`)

- **Core Escrow Realm (`idox`):** `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox` ([Explorer](https://onyx.testnets.gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox))
- **Token Realms (`idox_token_v2` / `cov_token_v3`):** Deployed & verified on `onyx-1` (`tokens/` holds the updated `100M IDOX` & `7M COV` decaying-curve realms ready for next deployment)

---

## Architecture

Idox splits execution cleanly between **deterministic Gno smart contracts (realms)** and **off-chain verification/audit services**, generalizing milestone-gated credit across any asset class (`AssetID` — parcel APN, equipment VIN/serial, PO hash, or project ID):

```text
+-------------------------------------------------------------------------+
|                  Gno.land Realms (Gno 0.9 / gnowork)                    |
|                                                                         |
|  [idox]                    [idox_creds]               [idox_pools]      |
|  - ProjectVault & draws    - Multi-domain Soulbound   - CoreTerms       |
|  - GuardrailPolicy         - Expiration/revocation    - Senior/Junior   |
|  - :agent/pending feed     - Cross-realm checks       - Change orders   |
|                                                       - $IDOX perks     |
|                                                                         |
|  [idox_appraisal]          [idox_token & cov_token]   [Render() UI]     |
|  - Asset/Location history  - 100M $IDOX (vest + burn) - Markdown views  |
|  - Transfer at closing     - 7M $COV (decaying curve) - Machine feeds   |
+-----------------------------------+-------------------------------------+
                                    ^
                     abci_query     |     gnokey maketx call
                   (:agent/pending) |     (AIAuditAndRelease / pool calls)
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
## Dual-Token Architecture (`$COV` & `$IDOX`)

- **`$COV` (Covenant — 7,000,000 Hard Cap, `BTC / 3`):**
  - Scarce governance and underwriting asset minted from verified AtomOne `$ATONE -> $PHOTON` burns plus a `1 / 1 / 3 COV` genesis drop and 15-day `>=100 PHOTON` half-claim bonus.
  - Uses an asymptotic BTC/Photon-style decaying issuance curve (`QuoteBurnCov`) that reduces mint output smoothly as remaining headroom approaches `7,000,000 COV`.
  - Streams `66.667% (2/3)` of ongoing burn mints pro-rata to `$IDOX` holders via an O(1) accumulator and `33.333% (1/3)` directly to the burn initiator.
- **`$IDOX` (100,000,000 Fixed Cap, Deflationary via `Burn`):**
  - High-velocity multi-vertical credit and protocol fuel: operators bond `$IDOX` (`ApplyIdoxOperatorBond`) to drop cash retainage holdbacks from **10% down to 2%**, and borrowers burn `$IDOX` (`ApplyIdoxFeeRebate`) for origination/draw fee discounts and `x402` dossier lookups.
  - **Allocation:** `25%` Builder & Operator Milestone Rewards · `20%` GnoSwap Liquidity & LP Incentives · `20%` GovDAO Treasury & Protocol Ops · `15%` Development Team Issuance (`10%` cliff + linear stream, `5%` shipping milestone bonuses) · `10%` LP-Gated Community Airdrop · `10%` Multi-Vertical Growth, Credit & Security Reserve.

---

## Agent & Harness Compatibility (Gnosh.ai & `gno-mcp`)

Idox's on-chain realms have **zero external AI dependencies** and are **harness-agnostic**. Because GnoVM executes deterministically, realms cannot make outbound LLM calls directly; instead, any off-chain runner—`idox-agent`, a **Gnosh.ai** agent, or a **`gno-mcp`** assistant—can read `Render()` Markdown and structured feeds and submit guardrail-bounded transactions.

---

## Security Model & Candid Trade-Offs

### What Is Enforced Deterministically Today
- **Hard Spend Ceilings & Rate Limits:** `MaxSinglePayout`, rolling 24-hour `DailySpendLimit` (~43,200 blocks), `CooldownBlocks`, and a `Paused` circuit breaker block unauthorized or rapid-fire draws on-chain.
- **Credential & Banker Isolation:** Multi-domain Soulbound credential checks enforce required qualifications (`gc_license`, `dot_carrier`, `epa_certified`, etc.), `BankerTypeOriginSend` (`IsUserCall()`) isolates incoming funds, and `BankerTypeRealmSend` disburses only after checks pass.
- **Fail-Closed Off-Chain Auditing:** `idox-agent` mirrors guardrails locally before spending gas, enforces a 5 MB IPFS fetch limit, and rejects low-confidence or malformed LLM responses.

### Honest Risks & Open Questions for Reviewers
1. **Cold-Start & "Doxxing" Friction:** Operators and contractors may resist putting real-world credentials and performance history on-chain due to privacy, tax visibility, or spam concerns—and lenders care heavily about lien priority, title insurance, and legal recourse rather than on-chain badges alone.
2. **Oracle & Off-Chain Reality Trust:** Even with deterministic Gno guardrails, off-chain multimodal AI or oracles still inspect off-chain media/IPFS data or attest to external events. Staged or misleading photos, auditor downtime, and subjective workmanship disputes remain real challenges.
3. **Yield, Liquidity & Regulatory Reality:** Promising spreads, idle-float rebates, Senior/Junior tranches, or PCV fee routing only works with real origination volume, low defaults, and careful draw-liquidity matching; commingled debt offerings also carry real-world legal/compliance constraints that code alone does not solve.

---
## Repository Layout & Product-Tier Roadmap

### Monorepo Structure (`ehartman85/IDOX`)
- **`realm/`** — Core `idox` milestone escrow and deterministic AI guardrail realm (`v1` live on Onyx)
- **`agent/`** — Off-chain Go multimodal auditor daemon (`idox-agent`)
- **`creds/`** — Multi-domain Soulbound GRC721 credentials (`idox_creds` — construction, equipment, clean energy, trade finance, commercial credit)
- **`pools/`** — Universal milestone-gated credit facilities, Senior/Junior tranches, change orders, PCV & `$IDOX` retainage/fee hooks (`idox_pools`)
- **`appraisal/`** — Location/asset-bound history & Property Passport (`idox_appraisal`)
- **`tokens/`** — `100M IDOX` and `7M COV` decaying-curve realms (`tokens/idox_token`, `tokens/cov_token`)
- **`mcp/`** — Zero-trust MCP server (`idox-mcp`) & deferred `x402-gateway`

### Product-Tier Roadmap

#### v1: Execution & Guardrail Engine *(Shipped on Onyx)*
- **Core Deliverables:** `idox` realm, `idox-agent` multimodal auditor daemon, native `Render()` UI, and `:agent/pending` feed.
- **Use Cases Unlocked:** Single-sponsor construction & rehab milestone escrows with on-chain trade badge verification (`gc_license`, `electrical_master`).
- **Key Guardrails:** `MaxSinglePayout`, rolling 24-hour `DailySpendLimit`, `CooldownBlocks`, `Paused` circuit breaker, `BankerTypeOriginSend` / `RealmSend` isolation, and a 5 MB bounded IPFS fetch.

#### v2: Multi-Vertical Credit, Credentials & Asset Records *(Active Build)*
- **Core Deliverables:** Multi-domain `idox_creds` (Soulbound GRC721), universal `idox_pools` (`CreateCreditFacility`, `ApplyIdoxOperatorBond`, `ApplyIdoxFeeRebate`), `idox_appraisal`, `RejectMilestone`, and a 24-hour dispute timelock.
- **Use Cases Unlocked:** Pooled RWA and commercial credit across construction rehabs, equipment/fleet financing, solar/clean-energy installs, purchase-order trade finance, and service retainers—with Senior/Junior tranches, append-only change orders, warranty bonds, and asset/location histories.
- **Key Guardrails:** Immutable per-facility `CoreTerms` snapshots, 10%–15% contingency sleeve, 15%–20% first-loss sponsor equity, and `$IDOX`-backed retainage reduction (10% -> 2%).

#### v3: Ecosystem Primitives, AI Guardrails & Token Flywheel
- **Core Deliverables:** `idox-mcp`, `idox_agent_vault`, `idox_bounties`, `idox_lp_guard`, `x402-gateway`, and the `100M IDOX` / `7M COV` token loop.
- **Use Cases Unlocked:** Autonomous AI agent treasury firewalls, Gno DAO/bug bounties, GnoSwap LP incentive vesting, parametric disaster relief, ecological restoration bounties, `x402` USDC dossier lookups, and the `$ATONE` decaying burn-to-mint loop.
- **Key Guardrails:** Zero-key MCP staging (Gnosh.ai, Claude, Cursor), read-only Arc USDC `x402` dossier gating, and deterministic VM spending caps for third-party AI agents.

### Deferred Implementation Note: PayGate x402 Gateway (`x402-gateway`)
Both `idox_creds` (`X402Slug` + `DossierHash`) and `idox_appraisal` (`X402Slug` + `ParcelHash`) expose on-chain hooks for selective disclosure of off-chain PII (trade licenses, COIs, deeds, and appraisal packets). The companion HTTP gateway (`x402-gateway`) is intentionally deferred to post-v2 rollout and follows **Option A (Read-Only Dossier Gating)**:
- **Cross-Chain Settlement Without USDC on Gno.land:** PayGate x402 settles USDC micropayments on Circle's Arc chain (chain ID `5042`) via EIP-3009 and Circle Facilitator Service, then proxies verified requests with an `X-Payment-Receipt` hash to the read-only Go upstream.
- **Zero Write/Mint Keys on Gateway:** The gateway only reads on-chain state from Gno.land (`idox_creds`, `idox_appraisal`, `idox_pools`), deduplicates `X-Payment-Receipt` hashes to block replays, and serves hash-verified off-chain dossiers.

---
## Quick Start (Local `gnodev`)

### 1. Start the Local Gno Chain & Web UI
```bash
cd ~/projects/idox
gnodev
for dir in ~/projects/idox ~/projects/idox-token ~/projects/cov-token ~/projects/idox-creds ~/projects/idox-pools ~/projects/idox-appraisal; do
  echo "=== GNO TEST: $dir ==="
  (cd "$dir" && gno test -v .)
done

(cd ~/projects/idox-agent && go test -v ./...)
cd ~/projects/idox-agent
go build -o idox-agent .

read -r -s -p "Enter devadmin password: " GNOKEY_PASS && echo ""
GNOKEY_PASS="$GNOKEY_PASS" ./idox-agent -verbose
Build Note
Portions of the code, test scaffolding, and documentation in this project were drafted and iterated with AI assistance (Gemini Neon) and reviewed, tested, and verified by the author. All on-chain guardrail logic, realm state design, and final submission checks were verified directly before release.
