# IDOX Realm Registry & Scope-Lock Tracker

Single source of truth for the active core IDOX packages and realms across `gnoland-1` (Mainnet) and `onyx-1` (Testnet).
> **Language Standard:** See [`GLOSSARY.md`](GLOSSARY.md) for the User-Facing vs. Developer Backend term map.

## Active Core Realms & Pure Packages

| Realm / Package | Plain-English Role | Mainnet (`gnoland-1`) | Testnet (`onyx-1`) | Frontend Portal | Realm Doc |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **`r/.../idox`** | Protected project accounts & built-in AI safety rules | **LIVE** | **LIVE** (`idox_v2`) | `idox.studio`, `grants` | [`realms/idox.md`](realms/idox.md) |
| **`r/.../idox_creds`** | Verified role badges (non-transferable Soulbound GRC721) | **LIVE** | **LIVE** | `idox.studio` (read-gated everywhere) | [`realms/idox_creds.md`](realms/idox_creds.md) |
| **`p/.../rooms` + `r/.../idox_rooms`** | Community boards & encrypted private project chats | **LIVE** | **LIVE** (`v3`) | `idox.studio`, `grants`, `dao` | [`realms/idox_rooms.md`](realms/idox_rooms.md) |
| **`p/.../dao` + `p/.../guard` + `r/.../dao_station`** | Community proposals, voting & treasury safety caps | **LIVE** (`2339947` / `2339950` / `2364948`) | Local `gnodev` | `dao.idox.studio` | [`realms/dao_station.md`](realms/dao_station.md) |
| **`r/.../multisig` + `r/.../dao_boards`** | On-demand shared wallets & open DAO forums | **LIVE** (`2340217` / `2340197`) | Local `gnodev` | `dao.idox.studio` | [`realms/dao_station.md`](realms/dao_station.md) |

## Companion Off-Chain Services

| Service | Repo | Plain-English Role | Status |
| :--- | :--- | :--- | :--- |
| **`idox-agent`** | `ehartman85/idox-agent` | Scoped AI proof checker with local spend firewall | Live on `onyx-1` / `gnodev` |
| **`idox-mcp`** | `ehartman85/idox-mcp` | Zero-key read & unsigned-tx bridge for AI assistants | Verified with Gemini CLI |

*(Experimental and deferred R&D modules—including `experimental/cdp-solo`—are intentionally parked off `main` and unmounted from public portals while core coordination tooling matures.)*
