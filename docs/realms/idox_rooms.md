# Realm Spec: `p/rooms` & `idox_rooms` (Community Boards & Private Project Chats)

- **On-Chain Paths (`gnoland-1` Mainnet):**
  - Pure Package: `gno.land/p/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/rooms`
  - Consumer Realm: `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox_rooms`
- **Status:** `LIVE (gnoland-1 Mainnet)` · `LIVE (onyx-1 as p/rooms_v2 + r/idox_rooms_v3)`
- **Owner Portals:** `idox.studio`, `grants.idox.studio`, `dao.idox.studio`

## 1. Plain-English Purpose
`idox_rooms` gives every project or grant its own **Community Board** (open thread) or **Private Project Chat** (encrypted room gated by active Verified Badges). Revoking a badge removes write access on the very next block.

## 2. What Is Built & Verified (Live on Mainnet)
- **`p/.../rooms`:** Zero-dependency dual-mode hub (`ModePublicBoard = 1`, `ModePrivateVault = 2`) with a pluggable `Gate` interface.
- **`r/.../idox_rooms`:** Plugs in `SoulboundGate` backed by `idox_creds.HasActiveCredential`.
- **Entrypoints & Reads:** `CreateRoom`, `PostPublic`, `RegisterEncryptionKey`, `SetWrappedKey`, `SyncEncryptedHead`, `:json/room/<roomID>?cursor=N`, and `CanAccess(roomID, addr)`.

## 3. Remaining Work
- [ ] **"Why You Can't Post" Helper:** Call `CanAccess` on connect and route missing-badge users to **Request Verification**.
- [ ] **Browser E2EE Key Flow:** Wire client-side encryption for Private Project Chats.

## 4. Scope Lock — Do Not Build Into `idox_rooms`
- **No plaintext private messages or raw files on-chain.**
- **No ungated DAO forums here** — open DAO discussions live in `dao_boards`.
