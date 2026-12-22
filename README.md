# IDOX

**Investment into Dreams and Opportunity (X = Experience)**
*Rule-Locked Milestone Funding, Deterministic AI Guardrails, Verifiable Badges & Modular DAO Tooling on Gno.land*

**ELi5:** Paying out grants, coordinating open-source bounties, or letting an AI agent manage a shared project budget usually forces a bad trade-off: slow manual approvals or handing over too much trust. IDOX replaces discretionary gatekeeping with an open rulebook on Gno.land. Project funds sit in a deterministic smart vault that unlocks step-by-step only when two conditions pass: **verified proof of completed work** and an **active non-transferable role badge**—protected by hard-coded spending ceilings and an instant pause switch that neither an AI nor any single operator can bypass.

---

## Live Ecosystem & Companion Repositories

- **Web Portals:** [Hub (`idox.studio`)](https://idox.studio) · [Grants (`grants.idox.studio`)](https://grants.idox.studio) · [DAO Station (`dao.idox.studio`)](https://dao.idox.studio)
- **Gno.land Mainnet (`gnoland-1`):** Namespace `g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne`
  - **Core Coordination Realms:** [`idox`](https://gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox) · [`idox_creds`](https://gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox_creds) · [`idox_rooms`](https://gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox_rooms)
  - **Reusable Pure Packages (`p/`):** [`p/.../rooms`](https://gno.land/p/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/rooms) · [`p/.../guard`](https://gno.land/p/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/guard) · [`p/.../dao`](https://gno.land/p/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/dao)
  - **DAO Tooling Realms:** [`dao_station`](https://gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/dao_station) · [`multisig`](https://gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/multisig) · [`dao_boards`](https://gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/dao_boards)
- **Companion Open-Source Repositories:**
  - [`ehartman85/idox-agent`](https://github.com/ehartman85/idox-agent) — Zero-dependency (~5 MB) Go daemon for scoped AI auditing & local spend firewalls
  - [`ehartman85/idox-mcp`](https://github.com/ehartman85/idox-mcp) — Zero-key Go MCP server (stdio & Streamable HTTP) for Gemini CLI, Claude Code, Cursor & Gnosh.ai
  - [`ehartman85/idox-dao-station`](https://github.com/ehartman85/idox-dao-station) — Modular DAO governance, treasury firewall, multisig factory & plain-English signer UI

---

## Core Primitives (Composable, Zero Lock-In)

IDOX is built as small, reusable Gno packages and realms so any builder, DAO, or AI workflow on Gno.land can adopt one piece or the full stack:

1. **Protected Project Accounts (`idox`):** Multi-step milestone vaults for grants, open-source sprints, and contributor agreements. Supports proof submissions, milestone rejections, builder reassignment, and safe CEI refunds of unreleased funds.
2. **Deterministic AI Spending Firewall (`p/guard` & `idox-agent`):** Hard-coded on-chain caps (`MaxSinglePayout`, rolling 24-hour `DailySpendLimit`, `CooldownBlocks`, and a `Paused` emergency stop) mirrored locally by `idox-agent`'s `wallet.Guard` policy engine and strict 5 MB IPFS fetch cap.
3. **Verifiable Soulbound Badges (`idox_creds`):** Non-transferable GRC721 role and qualification badges with expiration, instant revocation, and off-chain hash pointers—keeping personal data off the public ledger while letting smart contracts verify eligibility on every call.
4. **Dual-Mode Gated Rooms (`p/rooms`, `idox_rooms`, `dao_boards`):** Zero-dependency pure package supporting open community boards (`PUBLIC_BOARD`) and end-to-end encrypted project threads (`PRIVATE_VAULT` with wrapped keys + IPFS `HeadCID`) behind a pluggable `Gate` interface.
5. **Modular DAO & Zero-Key AI Tooling (`p/dao`, `dao_station`, `multisig`, `idox-mcp`):** Quorum/timelock proposals, on-demand M-of-N shared wallets, and a zero-key MCP server that lets AI assistants inspect live chain state and stage unsigned `MsgCall` payloads for human wallet sign-off.

---

## Architecture

IDOX runs with **no centralized backend server or database**. Gno.land realms enforce state and rules deterministically, serving both native Markdown (`Render()`) for Gnoweb and structured JSON (`:json/*`, `:agent/pending`) directly over JSON-RPC `abci_query`:

```text
+-------------------------------------------------------------------------+
|                  Gno.land Realms & Pure Packages (Gno 0.9)              |
|                                                                         |
|  [idox]                     [idox_creds]              [p/rooms]         |
|  - Milestone project vaults - Soulbound GRC721 badges - Public boards   |
|  - On-chain spend guardrails- Expiration & revocation - E2EE HeadCID    |
|  - Safe cancellation refunds- Cross-realm gate checks - Pluggable Gate  |
|                                                                         |
|  [p/guard]                  [p/dao & dao_station]     [multisig]        |
|  - Reusable spend firewall  - Proposals & timelocks   - M-of-N wallets  |
|  - Rolling window limits    - Badge/allowlist voting  - Shared sign-off |
+-----------------------------------+-------------------------------------+
                                    ^
                     abci_query     |     Adena / gnokey MsgCall
               (:json/* & :agent)   |     (SubmitProof / AIAuditAndRelease)
                                    v
+-------------------------------------------------------------------------+
|              Off-Chain Go Services (idox-agent & idox-mcp)              |
|                                                                         |
|  - idox-agent: Polls :agent/pending -> local wallet.Guard firewall ->   |
|    5 MB IPFS cap -> Multimodal LLM check -> isolated session signer     |
|  - idox-mcp:   Zero-key read queries & unsigned MsgCall tx builder      |
|    for Gemini CLI, Claude Code, Cursor & human Adena review             |
+-------------------------------------------------------------------------+
```

---
## Security Model & Candid Trade-Offs

### Enforced Deterministically On-Chain
- **Hard Spend Ceilings & Rate Limits:** `MaxSinglePayout`, rolling 24-hour `DailySpendLimit`, `CooldownBlocks`, and a `Paused` kill-switch prevent runaway or prompt-injected AI payouts at the VM level.
- **Role & Banker Isolation:** Active Soulbound badge checks enforce participation and payout rules, `BankerTypeOriginSend` (`IsUserCall()`) isolates incoming funds, and `BankerTypeRealmSend` disburses only after every check passes.
- **Zero-Key Agent & MCP Separation:** `idox-mcp` never holds private keys (it only stages unsigned transactions), and `idox-agent` runs an isolated low-balance session key behind a local policy firewall and 5 MB IPFS cap.

### Honest Risks & Open Engineering Questions
1. **Off-Chain Proof Evaluation Trust:** Deterministic Gno code enforces spending rules, but off-chain AI auditors still inspect external deliverables and media. Staged proofs, auditor downtime, and subjective quality disputes remain active areas for multi-auditor and human-in-the-loop escalation.
2. **Governance & Key Decentralization:** Early deployments rely on tight administrative controls during hardening; transitioning parameter and issuer controls to `dao_station` and `multisig` governance is an active engineering priority.
3. **Wallet & Onboarding UX:** Bringing everyday teams and grant contributors onto self-custody tools requires clear plain-English interfaces and native Gnoweb fallbacks without hiding critical transaction parameters.

---

## Repository Layout (`ehartman85/IDOX`)

- **`p/`** — Reusable pure Gno packages (`p/rooms`, `p/guard`, `p/dao`) with zero IDOX lock-in
- **`realm/`** — Core `idox` milestone vaults, deterministic guardrails, and `:json/*` / `:agent/pending` feeds
- **`creds/`** — Multi-domain Soulbound GRC721 badge registry (`idox_creds`)
- **`rooms/`** — Badge-gated community boards and encrypted project room hooks (`idox_rooms`)
- **`docs/`** — Architecture notes, plain-English glossary, and per-realm specifications (`docs/README.md`)
- **`index.html`** — Zero-middleware static Adena frontend hosted at [`idox.studio`](https://idox.studio)

*(Experimental R&D prototypes live on isolated branches—such as `experimental/cdp-solo`—strictly air-gapped from `main` and the core coordination stack.)*

---

## Quick Start (Local `gnodev`)

### 1. Run Local Chain & Realm Tests
```bash
cd ~/projects/idox
gnodev

# Run core package & realm unit tests
for dir in realm creds rooms; do
  if [ -d "$dir" ]; then
    echo "=== GNO TEST: $dir ==="
    (cd "$dir" && gno test -v .)
  fi
done
```

Open `http://127.0.0.1:8888/r/edwin/idox` for the native Gnoweb dashboard or `:agent/pending` for the structured proof-checker feed.

### 2. Run the Off-Chain Auditor (`idox-agent`) or MCP Server (`idox-mcp`)
```bash
# Scoped AI auditor daemon (dry-run by default; never broadcasts without -broadcast)
cd ~/idox-agent
go test -v ./internal/wallet
go build -o idox-agent ./cmd/idox-agent

# Zero-key MCP bridge for Gemini CLI / Claude Code / Cursor
cd ~/idox-mcp
go build -o idox-mcp ./cmd/idox-mcp
```

---

## Collaborating & Building Together

IDOX is currently built solo as an open-source foundation on Gno.land. The core primitives are live, tested, and intentionally kept modular so **Gno developers, security researchers, frontend engineers, and governance builders** can audit, extend, or build on top of the base architecture.

If you want to contribute, audit a realm, or explore building a team around verifiable coordination and AI guardrails on Gno.land, open an issue or PR in this repo or reach out through the community boards on `idox.studio`.

---

## Build Note

Portions of the code, test scaffolding, and documentation in this project were drafted and iterated with AI assistance (Gemini Neon) and reviewed, tested, and verified by the author. All on-chain guardrail logic, realm state design, and final submission checks were verified directly before release.
