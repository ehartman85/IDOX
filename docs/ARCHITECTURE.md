# IDOX Architecture & Backend Reference

IDOX runs with **no centralized backend server or database**. Deterministic Gno realms enforce custody, role checks, and spending rules on-chain, exposing both native Markdown (`Render()`) for Gnoweb and structured JSON (`:json/*`, `:agent/pending`) directly over Tendermint2 JSON-RPC `abci_query`.

---

## 1. Pure Packages (`p/`) — Zero Lock-In Building Blocks
* **`p/.../guard`** — Reusable on-chain spending firewall (`MaxSinglePayout`, rolling window spend limit, cooldown blocks, emergency pause).
* **`p/.../rooms`** — Zero-dependency dual-mode messaging engine (`ModePublicBoard = 1`, `ModePrivateVault = 2` E2EE `HeadCID`) behind a pluggable `Gate` interface.
* **`p/.../dao`** — Modular governance state machine with proposals, quorum, voting windows, and timelocks.

## 2. Core Realms (`r/`)
* **`r/.../idox`** — Milestone project accounts (`CreateVaultCSV`, `SubmitProof`, `AIAuditAndRelease`, `RejectMilestone`, `SwapContractor`, `CancelVault` with CEI refunds) plus `:json/*` and `:agent/pending` feeds.
* **`r/.../idox_creds`** — Non-transferable Soulbound GRC721 role badges with expiration, revocation, off-chain hash references, and cross-realm `HasActiveCredential` checks.
* **`r/.../idox_rooms`** — Badge-gated community boards and encrypted project rooms wired to `p/.../rooms` and `idox_creds`.
* **`r/.../dao_station`, `r/.../multisig`, `r/.../dao_boards`** — Guarded proposal execution, on-demand M-of-N shared wallets, and open community boards.

## 3. Off-Chain Go Services
* **`idox-agent` (`ehartman85/idox-agent`):** Lightweight (~5 MB) Go auditor polling `:agent/pending`, enforcing a local `wallet.Guard` policy and 5 MB IPFS cap before submitting scoped `AIAuditAndRelease` calls.
* **`idox-mcp` (`ehartman85/idox-mcp`):** Zero-key Go MCP server (stdio & Streamable HTTP) exposing read-only RPC queries and unsigned `MsgCall` builders for Gemini CLI, Claude Code, Cursor, and Gnosh.ai.

## 4. Zero-Middleware Web Portals
* **`idox.studio`** — Core milestone vault, badge, and board hub (static HTML + Adena Wallet + `abci_query`).
* **`grants.idox.studio`** — Open-source grant and milestone RFP portal.
* **`dao.idox.studio`** — Plain-English proposals, shared wallets, boards, and AI transaction reviewer.
