# Realm Spec: `p/rooms` & `idox_rooms` (Community Boards & Private Project Chats)

- **On-Chain Paths (`gnoland-1` Mainnet):**
  - Reusable Engine (Pure Package): `gno.land/p/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/rooms`
  - Live Consumer Realm: `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox_rooms`
- **Status:** `LIVE (gnoland-1 Mainnet)` · `LIVE (onyx-1 as p/rooms_v2 + r/idox_rooms_v3)`
- **Owner Portals:** All 4 portals (`idox.studio`, `grants`, `launchpad`, `dao`)

## 1. Plain-English Purpose (For Everyday Users)
`idox_rooms` gives every project, grant, or community proposal its own built-in **Community Board** or **Private Project Chat**.
- **Community Boards** are open discussion threads tied directly to a project.
- **Private Project Chats** are encrypted spaces where only wallets with the right **Verified Badge** can post or hold room keys. If a badge expires or is revoked, write access stops on the next block.

## 2. What Is Built & Verified (Live on Mainnet)
- **`p/.../rooms` (Pure Package):** Zero-dependency dual-mode messaging hub (`ModePublicBoard = 1`, `ModePrivateVault = 2`) with a pluggable `Gate` interface.
- **`r/.../idox_rooms` (Consumer Realm):** Plugs in `SoulboundGate` backed by `idox_creds.HasActiveCredential`.
- **Write Functions:** `CreateRoom`, `PostPublic`, `RegisterEncryptionKey`, `SetWrappedKey`, `SyncEncryptedHead`.
- **Read Routes:** `Render("")`, `:json/room/<roomID>` (supports `?cursor=N`), and `CanAccess(roomID, addr)`.
- **Safety Rules:** Instant revocation on next block; no plaintext private messages on-chain (only wrapped keys + encrypted IPFS `HeadCID`).

## 3. Remaining Work (Strict Checklist)
- [ ] **Plain-English Board UI on `idox.studio`:** Replace `PostPublic` and raw badge codes with *"Post Update"* and friendly badge labels.
- [ ] **"Why You Can't Post" Helper:** Call `CanAccess` on connect and link missing-badge users straight to **Request Verification**.
- [ ] **Browser E2EE Key Flow (v2 Polish):** Wire client-side encryption for Private Project Chats once public boards are smooth.

## 4. Scope Lock — Do Not Build Into `idox_rooms`
- **No raw private messages or files on-chain.**
- **No standalone social/chat app yet** — keep boards embedded inside projects, grants, pools, and proposals.
- **No ungated DAO forums here** — open forums stay in `dao_boards`.
