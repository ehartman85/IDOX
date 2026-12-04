# Idox

**AI-Guarded Real-World Asset (RWA) Milestone Escrow, Verifiable Trade Credential & Lending Protocol on Gno.land**

**ELi5:** On the internet, people usually hide behind fake names—but in the real world, nobody lends you money or hires you for a big job unless you prove who you are. With Idox ("I dox"), you voluntarily verify your real licenses and track record on-chain, and a rule-locked smart vault pays you out step-by-step as an AI checks your work—without giving the AI or any middleman power to break the rules.

---

## Why It's Called "Idox"

In real-world contracting and asset development, anonymity breaks trust—you have to put your identity and licenses on the line to get paid. **Idox** turns voluntary, verifiable on-chain credentials into the key that unlocks automated, AI-audited milestone payouts, while keeping sensitive personal documents gated off-chain rather than dumped in plaintext on a public ledger.

---

## The Problem

Managing real-world project draws (property rehabs, construction tranches, or technical deliverables) requires verifying two things:
1. **Proof of Work:** The milestone deliverable was actually completed.
2. **Proof of Qualification:** The contractor performing the work holds the required trade credentials.

Giving an autonomous AI agent a wallet to audit submissions and release funds solves the manual bottleneck, but introduces a critical risk: an LLM can hallucinate, get prompt-injected, or drain a treasury. Meanwhile, "off-chain RWA" models that keep underwriting and asset control behind closed doors risk turning the blockchain into a passive receipt ledger rather than enforcing rules deterministically.

---

## Architecture

Idox splits the workflow cleanly between **deterministic Gno smart contracts (realms)** and **off-chain verification/audit services**, combining credentials, milestone escrow, lending pools, token/governance primitives, and property records:

```text
+-------------------------------------------------------------------------+
|                  Gno.land Realms (Gno 0.9 / gnowork)                    |
|                                                                         |
|  [idox]                    [idox_creds]               [idox_pools]      |
|  - ProjectVault & draws    - Soulbound trade creds    - CoreTerms       |
|  - GuardrailPolicy         - Expiration/revocation    - Senior/Junior   |
|  - :agent/pending feed     - Cross-realm checks       - Change orders   |
|                                                       - Float & PCV     |
|                                                                         |
|  [idox_appraisal]          [idox_token & cov_token]   [Render() UI]     |
|  - LocationID history      - 7M cap $IDOX + 33% drop  - Markdown views  |
|  - Transfer at closing     - 66.7/33.3 $COV split     - Machine feeds   |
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
+-------------------------------------------------------------------------+Core Components & Realms
Milestone Escrow & Guardrails (~/projects/idox): Multi-tranche escrow vaults (ProjectVault), BankerTypeOriginSend + IsUserCall() deposit guards, BankerTypeRealmSend payouts, GuardrailPolicy enforcement, native Render() Markdown views, and the :agent/pending structured feed.

Off-Chain Go Auditor (~/projects/idox-agent): Zero-dependency Go poller and gnokey signer with an OpenAI-compatible HTTP LLMAuditor (Gemini, OpenAI, OpenRouter, or local Ollama), 5 MB bounded IPFS fetch, nested photo loading, fail-closed confidence checks, and 160-character on-chain audit notes.

Soulbound Trade Credentials (~/projects/idox-creds / idox_creds): Non-transferable GRC721-style trade credentials with expiration, renewal, revocation, cross-realm checks, and selective-disclosure hooks (DossierHash + X402Slug).

Contract Lending Pools, Job Board & PCV (~/projects/idox-pools / idox_pools): Immutable CoreTerms snapshots, Senior/Junior tranche seeding, append-only change orders with contingency caps and borrower overage enforcement, repayment waterfall claims, job board/detail/feed Render() views, advisory risk memos, self-funded remodel float rebates, and PCV fee buckets.

Property Appraisal Registry (~/projects/idox-appraisal / idox_appraisal): Location-bound (LocationID) property histories tracking milestones, change orders, inspections, verified spend, and ownership transfers at closing or refinance, with optional X402Slug hooks.

Token & Burn-to-Mint Primitives (~/projects/idox-token, ~/projects/cov-token): Fixed 7,000,000 $IDOX supply with a 33% (2,310,000) governance voter allocation bucket, plus $COV minting split 66.667% (2/3) to $IDOX holders and 33.333% (1/3) to the burn initiator, wired with GovDAO (gno.land/r/gov/dao) execution hooks.

---

---

## Repository Layout & Product-Tier Roadmap

### Monorepo Structure (`ehartman85/IDOX`)

All Gno realms and Go services live inside this single repository so cross-realm types, integration tests, and deployments stay unified:

- **`realm/`** — Core `idox` milestone escrow and deterministic AI guardrail realm (`v1` live on Onyx)
- **`agent/`** — Off-chain Go multimodal auditor daemon (`idox-agent`)
- **`creds/`** — Soulbound GRC721 trade and municipal inspector credentials (`idox_creds`)
- **`pools/`** — Contract-driven lending pools, Senior/Junior tranches, change orders, and PCV (`idox_pools`)
- **`appraisal/`** — Location-bound property history and Property Passport (`idox_appraisal`)
- **`tokens/`** — `$IDOX` and `$COV` tokenomics and snapshot/claim tooling (`cov-snapshot`)
- **`mcp/`** — Zero-trust MCP server (`idox-mcp`) and deferred `x402-gateway`

---

### Product-Tier Roadmap

#### v1: Execution & Guardrail Engine *(Shipped on Onyx)*
- **Core Deliverables:** `idox` realm, `idox-agent` multimodal auditor daemon, native `Render()` UI, and `:agent/pending` feed.
- **Use Cases Unlocked:** Single-sponsor construction and rehab milestone escrows with on-chain trade badge verification (`gc_license`, `electrical_master`).
- **Key Guardrails:** `MaxSinglePayout`, rolling 24-hour `DailySpendLimit`, `CooldownBlocks`, `Paused` circuit breaker, `BankerTypeOriginSend` / `RealmSend` isolation, and a 5 MB bounded IPFS fetch.

#### v2: Credit, Credentials & Property Records *(Active Build / Grant Track)*
- **Core Deliverables:** `idox_creds` (Soulbound GRC721), `idox_pools`, `idox_appraisal`, `RejectMilestone`, and a 24-hour dispute timelock.
- **Use Cases Unlocked:** Pooled RWA rehab lending with Senior/Junior tranches, append-only change orders, subcontractor/lien releases, defect warranty bonds, municipal permit oracles, and location-bound property history (`idox_appraisal`).
- **Key Guardrails:** Immutable per-contract `CoreTerms` snapshots, 10%–15% contingency sleeve, 15%–20% first-loss sponsor equity, and reputation-tiered retainage.

#### v3: Ecosystem Primitives, AI Guardrails & Token Flywheel
- **Core Deliverables:** `idox-mcp`, `idox_agent_vault`, `idox_bounties`, `idox_lp_guard`, `x402-gateway`, and the `$IDOX` / `$COV` token loop.
- **Use Cases Unlocked:** Autonomous AI agent treasury firewalls, Gno DAO/bug bounties, GnoSwap LP incentive vesting, parametric disaster relief, ecological restoration bounties, `x402` USDC dossier lookups, and the `$ATONE` burn / `$COV` fee-offset flywheel.
- **Key Guardrails:** Zero-key MCP staging (Gnosh.ai, Claude, Cursor), read-only Arc USDC `x402` dossier gating, and deterministic VM spending caps for third-party AI agents.

---

### Deferred Implementation Note: PayGate x402 Gateway (`x402-gateway`)

Both `idox_creds` (`X402Slug` + `DossierHash`) and `idox_appraisal` (`X402Slug` + `ParcelHash`) expose on-chain hooks for selective disclosure of off-chain PII (trade licenses, COIs, deeds, and appraisal packets). The companion HTTP gateway (`x402-gateway`) is intentionally deferred to post-v2 rollout and follows **Option A (Read-Only Dossier Gating)**:

- **Cross-Chain Settlement Without USDC on Gno.land:** PayGate x402 settles USDC micropayments on Circle's Arc chain (chain ID `5042`) via EIP-3009 and Circle Facilitator Service, then proxies verified requests with an `X-Payment-Receipt` hash to the read-only Go upstream.
- **Zero Write/Mint Keys on Gateway:** The gateway only reads on-chain state from Gno.land (`idox_creds`, `idox_appraisal`, `idox_pools`), deduplicates `X-Payment-Receipt` hashes to block replays, and serves hash-verified off-chain dossiers.
- **Testing Path:** Verify locally first using Go `httptest` mocks (`402` challenge, receipt replay rejection, and live `gnodev` realm reads) before exposing behind PayGate `/api/x402/<slug>` on Arc.

---

## Build Note

Portions of the code, test scaffolding, and documentation in this project were drafted and iterated with AI assistance (Gemini Neon) and reviewed, tested, and verified by the author. All on-chain guardrail logic, realm state design, and final submission checks were verified directly before release.
