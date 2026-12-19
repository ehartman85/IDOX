# IDOX

**Investment into Dreams and Opportunity (X = Experience)**
*Universal Milestone-Gated Funding, Verifiable Badges & Deterministic AI Guardrails on Gno.land*

**ELi5:** Normally, funding a startup, paying out a grant, or enforcing a contract relies on middlemen, paperwork, or someone in a back office deciding when to release money. IDOX replaces that with an open rulebook: funds sit in a smart lockbox, an automated AI checker reviews proof that each step got done, and hard-coded safety rules on the blockchain only unlock the money when every rule and verified badge checks out.

---

## Live Portals & On-Chain Deployments

- **Web Portals:** [Hub (`idox.studio`)](https://idox.studio) · [Grants (`grants.idox.studio`)](https://grants.idox.studio) · [Launchpad (`launchpad.idox.studio`)](https://launchpad.idox.studio) · [DAO Station (`dao.idox.studio`)](https://dao.idox.studio)
- **Mainnet (`gnoland-1`):** [`gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox`](https://gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox)
- **Onyx Testnet (`onyx-1`):** [`onyx.testnets.gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox`](https://onyx.testnets.gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox)
- **Companion Repos:** [`ehartman85/idox-agent`](https://github.com/ehartman85/idox-agent) · [`ehartman85/idox-mcp`](https://github.com/ehartman85/idox-mcp)

---

## Documentation Hub

Start in [`docs/`](docs/README.md) for the full breakdown:

- **[Overview (`docs/OVERVIEW.md`)](docs/OVERVIEW.md)** — What IDOX is, bridging bank-dependent users to sovereign DeFi, and core concepts.
- **[Use Cases (`docs/USE_CASES.md`)](docs/USE_CASES.md)** — Startup crowdfunding, universal contract templates, DAO/AI coordination, and real-world applications.
- **[Architecture & Backend (`docs/ARCHITECTURE.md`)](docs/ARCHITECTURE.md)** — Pure packages (`p/`), on-chain realms (`r/`), off-chain Go services, and zero-middleware RPC routes.
- **[Language Guide (`docs/GLOSSARY.md`)](docs/GLOSSARY.md)** — Everyday user-facing terms mapped to exact on-chain identifiers.
- **[Realm Registry (`docs/REALM_INDEX.md`)](docs/REALM_INDEX.md)** — Live status across `gnoland-1` and `onyx-1` plus per-realm specs (`docs/realms/`).

---

## One Engine, Built for Anything With a Contract

Any agreement with defined terms, parties, and deliverables can plug into IDOX using semi-populated contract templates and locked `CoreTerms` snapshots:

- **Startup Crowdfunding & Launchpads:** Founders post RFPs and KPIs; community backers fund **Shared Funding Pools** that unlock step-by-step on verified milestones, with bounded scope changes (`ChangeOrder`) drawn from a 10%–15% Reserve Buffer.
- **DAO Grants, Bounties & AI Firewalls:** Automate routine contributor payouts and give autonomous AI agents a non-custodial spending box enforced deterministically by the GnoVM.
- **Community, Commissions & Future Regulated Verticals:** Protect vendor deposits, ecological/disaster micro-grants, and service retainers today—with commercial credit, equipment, clean energy, and real-estate rails staged for activation post-funding.

---

## Architecture

IDOX runs with **no centralized backend server or database**. Deterministic Gno smart contracts hold funds and enforce rules, while lean Go services handle off-chain proof inspection and AI tool integration:

```text
+-------------------------------------------------------------------------+
|                  Gno.land Realms & Pure Packages (Gno 0.9)              |
|                                                                         |
|  [idox]                    [idox_creds]               [idox_pools]      |
|  - ProjectVault & steps    - Soulbound Verified       - CoreTerms       |
|  - Built-In Safety Rules     Badges (multi-vertical)  - Priority/Growth |
|  - DeFi-Lite Shared Pools  - Expiration/revocation    - Change orders   |
|                                                                         |
|  [idox_rooms & p/rooms]    [idox_appraisal]           [dao_station]     |
|  - Public boards & E2EE    - Permanent AssetID        - p/dao + p/guard |
|  - Badge-gated access        work & audit timelines   - Community votes |
+-----------------------------------+-------------------------------------+
                                    ^
                     abci_query     |     Adena / gnokey MsgCall
               (:json/* & :agent)   |     (SubmitProof / AIAuditAndRelease)
                                    v
+-------------------------------------------------------------------------+
|              Off-Chain Go Services (idox-agent & idox-mcp)              |
|                                                                         |
|  1. Polls :agent/pending & mirrors on-chain safety rules locally        |
|  2. Fetches IPFS proof bundles (strict 5 MB cap)                        |
|  3. Evaluates deliverables via Multimodal LLM (Gemini / OpenAI / Ollama)|
|  4. Fail-closed check -> submits release tx via isolated session key    |
+-------------------------------------------------------------------------+
```

---
## Repository Layout (`ehartman85/IDOX`)

- **`docs/`** — Modular project documentation (`OVERVIEW`, `USE_CASES`, `ARCHITECTURE`, `GLOSSARY`, `REALM_INDEX`, `realms/`)
- **`p/`** — Reusable pure Gno packages (`p/rooms`, `p/guard`, `p/dao`) with zero IDOX lock-in
- **`realm/`** — Core `idox` Protected Project Accounts, Built-In Safety Rules, and `DeFi-Lite` shared pools
- **`creds/`** — Multi-vertical Soulbound GRC721 Verified Badges (`idox_creds`)
- **`pools/`** — Universal contract-driven funding pools, Priority/Growth tiers, and 3-party draft sign-off (`idox_pools`)
- **`rooms/`** — Badge-gated community boards and encrypted project chats (`idox_rooms`)
- **`appraisal/`** — Permanent, transferable `AssetID` / `LocationID` work histories (`idox_appraisal`)
- **`tokens/`** — `100M $IDOX` utility/rebate token and `7M $COV` decaying burn-to-mint realms (`idox_token`, `cov_token`)
- **`agent/` & `mcp/`** — Companion specs for `idox-agent` (scoped AI auditor), `idox-mcp` (zero-key MCP bridge), and deferred `x402-gateway`

---

## Dual-Token Architecture (`$IDOX` & `$COV`)

- **`$IDOX` (100,000,000 Fixed Cap, Deflationary via `Burn`):** Powers protocol fee rebates, operator retainage reductions (dropping cash holdbacks from **10% down to 2%**), and pool incentives.
- **`$COV` (7,000,000 Hard Cap, `BTC / 3`):** Scarce governance and underwriting asset minted along a decaying curve from verified AtomOne `$ATONE` burns, streaming `2/3` of ongoing burn mints to `$IDOX` holders and `1/3` to the burn initiator.

---

## Security Model & Candid Trade-Offs

### Enforced Deterministically On-Chain
- **Hard Spend Ceilings & Rate Limits:** `MaxSinglePayout`, rolling 24-hour `DailySpendLimit` (~43,200 blocks), `CooldownBlocks`, and a `Paused` emergency stop block unauthorized or rapid-fire payouts even if an AI hallucinates or gets prompt-injected.
- **Credential & Banker Isolation:** Active Soulbound badge checks enforce role eligibility, `BankerTypeOriginSend` (`IsUserCall()`) isolates deposits, and `BankerTypeRealmSend` disburses only after every check passes.
- **Fail-Closed Off-Chain Auditing:** `idox-agent` enforces a local `wallet.Guard` policy firewall (`policy.json`), a 5 MB IPFS fetch cap, and rejects low-confidence or malformed LLM outputs.

### Honest Risks & Open Questions
1. **Oracle & Off-Chain Reality Trust:** Smart contracts enforce money rules deterministically, but off-chain AI still evaluates external media and deliverables. Staged proofs, auditor downtime, and subjective quality disputes remain active engineering challenges.
2. **Liquidity & Real-World Enforcement:** Structured pools and yield tiers require genuine project volume, healthy draw-liquidity matching, and—for regulated real-world verticals—dedicated legal and compliance frameworks before activation.
3. **Cold-Start & Onboarding Friction:** Moving everyday founders, contributors, and backers from traditional accounts to self-custody wallets takes intuitive UX and clear defaults, which is why all portals hide raw units (`ugnot`) and contract internals.

---
## Quick Start (Local `gnodev`)

### 1. Start the Local Gno Chain & Web UI
```bash
cd ~/projects/idox
gnodev
```

Open `http://127.0.0.1:8888/r/edwin/idox` in your browser for the native Gnoweb dashboard, or `:agent/pending` for the structured proof-checker feed.

### 2. Run Realm & Agent Tests
```bash
for dir in realm creds pools rooms appraisal tokens/idox_token tokens/cov_token; do
  if [ -d "$dir" ]; then
    echo "=== GNO TEST: $dir ==="
    (cd "$dir" && gno test -v .)
  fi
done
```

### 3. Build & Run the Off-Chain Auditor (`idox-agent`)
```bash
cd ~/idox-agent
go test -v ./...
go build -o idox-agent ./cmd/idox-agent
./idox-agent -once -verbose
```

---

## Build Note

Portions of the code, test scaffolding, and documentation in this project were drafted and iterated with AI assistance (Gemini Neon) and reviewed, tested, and verified by the author. All on-chain guardrail logic, realm state design, and final submission checks were verified directly before release.
