# Idox

**AI-Guarded Real-World Asset (RWA) Milestone Escrow, Verifiable Trade Credential & Lending Protocol on Gno.land**

**ELi5:** Imagine you hire a contractor to fix up a house and put the money in a smart lockbox. Instead of handing over all the cash up front or trusting a robot to do whatever it wants with the money, Idox checks the builder's real-world license, lets an AI look at proof that the work actually got done, and only unlocks each chunk of money if it passes strict safety rules written in code.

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

## Build Note

Portions of the code, test scaffolding, and documentation in this project were drafted and iterated with AI assistance (Gemini Neon) and reviewed, tested, and verified by the author. All on-chain guardrail logic, realm state design, and final submission checks were verified directly before release.
