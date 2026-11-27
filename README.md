# IDOX
# Idox

**AI-Guarded Real-World Asset (RWA) Milestone Escrow & Verifiable Trade Credential Protocol on Gno.land**

The name is literal: in real-world contracting and asset development, anonymity breaks trust—you have to put your identity and licenses on the line to get paid. **Idox** turns voluntary, verifiable on-chain credentials into the key that unlocks automated, AI-audited milestone payouts.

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

