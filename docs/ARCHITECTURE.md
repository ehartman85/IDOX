# IDOX System Architecture & Backend Interface

IDOX is organized into three modular layers so other Gno.land developers and DAOs can reuse individual pieces without lock-in. For live deployment status and per-realm specs, see [`REALM_INDEX.md`](REALM_INDEX.md).

---

## 1. System Modules

### A. Reusable Pure Libraries (`p/` Packages)
* **`p/edwin/rooms` (Live):** Zero-dependency dual-mode messaging package (`PUBLIC_BOARD` and encrypted `PRIVATE_VAULT` with IPFS `HeadCID`) using a pluggable `Gate` interface.
* **`p/edwin/guard` (`idoxguard`):** Standalone treasury firewall enforcing `MaxSinglePayout`, rolling 24-hour `DailySpendLimit`, `CooldownBlocks`, and a `Paused` kill-switch for any DAO or AI agent vault.
* **`p/edwin/dao`:** Modular proposal, quorum, and timelock engine designed to snap into guarded vaults and credential gates.

### B. On-Chain Realms (`r/` Applications)
Deployed across Gno.land Mainnet (`gnoland-1`) and Onyx Testnet (`onyx-1`):
* **`idox`:** Core Protected Project Accounts, Built-In Safety Rules, `BankerTypeOriginSend` / `BankerTypeRealmSend` fund isolation, safe cancellation refunds, template instantiation, and `DeFi-Lite` shared funding pools.
* **`idox_creds`:** Multi-domain Soulbound GRC721 badge registry with an admin-managed Role & Vertical Directory (`grants`, `dao_treasury`, `launchpad`, `universal`, and staged regulated verticals) supporting expiration, revocation, and phased decentralization (solo admin -> delegated issuers -> GovDAO sign-off).
* **`idox_pools`:** Universal contract-driven funding pools with immutable `CoreTerms`, Priority/Growth repayment waterfalls, append-only change orders (10%–15% Reserve Buffer), 3-party draft sign-off, and `$IDOX` fee/retainage perks.
* **`idox_appraisal`:** Permanent, transferable work and audit histories tied to any `AssetID` or `LocationID`.
* **`idox_rooms`:** A ~60-line realm connecting `p/edwin/rooms` to live `idox_creds` badge checks.
* **`dao_station`:** Governance realm connecting `p/edwin/dao`, `p/edwin/guard`, and `idox_creds` (`dao.idox.studio`).
* **`tokens/` (`idox_token` & `cov_token`):** Implements the 100M `$IDOX` allocation/vesting/burn sink and the 7M `$COV` decaying burn-to-mint curve.

### C. Off-Chain Services (Go Daemons & Gateways)
* **`idox-agent`:** A ~5 MB zero-dependency Go daemon with a local `wallet.Guard` policy firewall (`policy.json`), isolated session signer (`agent-session-1`), 5 MB IPFS fetch cap, and fail-closed multimodal LLM review (Gemini, OpenAI, OpenRouter, or local Ollama).
* **`idox-mcp`:** A zero-key Go Model Context Protocol server (stdio and Streamable HTTP) exposing typed tools for vaults, limits, credentials, rooms, and DAO proposals so AI assistants like Gemini CLI, Claude, Cursor, and Gnosh.ai can inspect state and stage unsigned transactions safely.
* **`x402` Gateway:** A zero-key HTTP 402 pay-per-request gateway (built on `gnolang/x402`) that verifies on-chain hashes and serves private off-chain dossiers only to paying or authorized requesters (deferred post-v2).

---

## 2. The Backend Interface (How Everything Communicates)

IDOX runs with **no centralized backend server or database**. The Gno.land blockchain serves both the data and the rules directly to web portals, wallets, and AI tools.

### Reading Data (Zero-Middleware Queries)
Frontends and tools query realms directly via JSON-RPC `abci_query` (`vm/qrender`) using `<REALM_PATH>:<ROUTE>`:

* **Web Portals (`:json/*`):** Structured JSON feeds (`:json/policy`, `:json/vaults`, `:json/vault/{id}`, `:json/builder/{addr}`, `:json/audits`, `:json/defi`, `json/room/<id>`, `:board/feed`) power the static Adena-connected portals (`idox.studio`, `grants.idox.studio`, `launchpad.idox.studio`, `dao.idox.studio`).
* **Native Browser Fallback (`Render()`):** Built-in Markdown dashboards (`/`, `:vault/{id}`, `:audits`, `:defi`) render natively on Gnoweb—meaning the protocol remains 100% usable even if every custom website went offline.
* **Proof-Checker Feed (`:agent/pending`):** Emits clean `POLICY|` and `ITEM|` lines so `idox-agent` can poll pending work without scraping HTML.

### Writing Data & End-to-End Payout Flow
Users sign transactions directly from their browser using **Adena Wallet** (`window.adena.DoContract` / `MsgCall`), while the automated checker uses its isolated session key:

1. **Contract Setup:** A founder, sponsor, or shared pool selects a contract template, plugs in custom parameters, pins the agreement to IPFS, and locks funds into a Protected Project Account or Shared Funding Pool with defined milestones, required badges, and safety limits.
2. **Work & Proof:** The assigned operator completes a milestone, pins the evidence bundle (under 5 MB) to IPFS, and signs `SubmitProof`.
3. **Off-Chain Check:** `idox-agent` spots the pending step on `:agent/pending`, runs its local `wallet.Guard` firewall, downloads the IPFS bundle, and evaluates it against the milestone's rubric with a multimodal LLM.
4. **On-Chain Enforcement & Settlement:** If approved, `idox-agent` calls `AIAuditAndRelease`. The Gno realm independently verifies the operator's active badge, single-payout cap, 24-hour spend limit, cooldown timer, and pause switch. If every rule passes, funds release instantly; if any rule fails, the transaction deterministically reverts.
