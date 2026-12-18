# IDOX Realm Registry & Scope-Lock Tracker

Single source of truth for every IDOX package and realm across `gnoland-1` (Mainnet) and `onyx-1` (Testnet).
**Rule:** Before adding a new feature to any realm or frontend, check its **Scope Lock** section so we finish and polish what is live instead of overbuilding.

> **Language Standard:** See [`GLOSSARY.md`](GLOSSARY.md) for the User-Facing vs. Developer Backend term map.

## Live & Staged Realms

| Realm / Package | Plain-English Role | Mainnet (`gnoland-1`) | Testnet (`onyx-1`) | Frontend Portal | Realm Doc |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **`r/.../idox`** | Protected project accounts, built-in safety rules & shared funding pools | **LIVE** | **LIVE** (`idox_v2`) | `idox.studio`, `grants`, `launchpad` | [`realms/idox.md`](realms/idox.md) |
| **`r/.../idox_creds`** | Verified role & license badges (non-transferable) | **LIVE** | **LIVE** | `idox.studio` (read-gated everywhere) | [`realms/idox_creds.md`](realms/idox_creds.md) |
| **`p/.../rooms` + `r/.../idox_rooms`** | Public discussion boards & encrypted private rooms | **LIVE** | **LIVE** (`v3`) | All 4 portals | [`realms/idox_rooms.md`](realms/idox_rooms.md) |
| **`r/.../idox_pools`** | Multi-tranche credit facilities, 3-of-3 drafts & change orders | **LIVE** | Staged | `launchpad.idox.studio` / `idox.studio` | [`realms/idox_pools.md`](realms/idox_pools.md) |
| **`r/.../idox_appraisal`** | Permanent property & asset work history ledger | **LIVE** | Staged | `idox.studio` (pending UI card) | [`realms/idox_appraisal.md`](realms/idox_appraisal.md) |
| **`p/.../dao` + `p/.../guard` + `r/.../dao_station`** | Community proposals, voting & treasury safety caps | `p/dao`, `p/guard` **LIVE** · `r/dao_station` **GPAS** | Local `gnodev` | `dao.idox.studio` | [`realms/dao_station.md`](realms/dao_station.md) |
| **`r/.../multisig` + `r/.../dao_boards`** | On-demand shared wallets & open DAO boards | Local `gnodev` | Local `gnodev` | `dao.idox.studio` | [`realms/dao_station.md`](realms/dao_station.md) |
| **`r/.../idox_token` + `r/.../cov_token`** | `$IDOX` (100M) utility & `$COV` (7M) decaying burn-to-mint | Deferred | **LIVE** (`v2`/`v3`) | Static calculator only | [`realms/tokens.md`](realms/tokens.md) |

## Companion Off-Chain Services

| Service | Repo | Plain-English Role | Status |
| :--- | :--- | :--- | :--- |
| **`idox-agent`** | `ehartman85/idox-agent` | Scoped AI auditor daemon with local spend firewall | Live on `onyx-1` / `gnodev` |
| **`idox-mcp`** | `ehartman85/idox-mcp` | 11-tool read & unsigned-tx bridge for AI assistants | Verified with Gemini CLI |
| **`x402-gateway`** | `ehartman85/IDOX/x402` | Pay-per-view private dossier server (native GNOT / Arc USDC) | **Deferred (Post-v2)** |
