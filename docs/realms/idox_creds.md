# Realm Spec: `idox_creds` (Verified Badges)

- **On-Chain Path:** `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox_creds`
- **Status:** `LIVE (gnoland-1 Mainnet)` · `LIVE (onyx-1)` · Phased issuer delegation staged locally
- **Owner Portals:** `idox.studio` (wallet-gated Issuer Console + Request Verification) · Read-gated across `grants` and `dao`

## 1. Plain-English Purpose
`idox_creds` is a **Verified Badge Wallet**. Trusted verifiers issue non-transferable role badges directly to contributor wallets. Sensitive verification files never go on-chain; only active status, scope, and expiration are checked automatically when releasing milestone payouts or gating private rooms.

## 2. What Is Built & Verified (Live on Mainnet)
- **Non-Transferable Enforcement:** Standard GRC721 transfer calls deterministically revert.
- **Preset + Custom Badge Keys (`credType`):** Supports ecosystem presets (`dao_reviewer`, `grant_recipient`, `security_auditor`, `core_builder`) or any exact-match custom key.
- **Lifecycle Controls:** Issuance (`MintDomainCredential`), expiration, renewal, instant revocation, off-chain hash pointers, and cross-realm `HasActiveCredential` checks.

## 3. Remaining Work
- [x] **Wallet-Gated Issuer Console on `idox.studio`:** Regular users see **Request Verification**; admin/demo wallets see issuance controls.
- [ ] **Wire `dao_station` Governance Delegation:** Transition badge issuance authority from single-admin to DAO/multisig oversight.

## 4. Scope Lock — Do Not Build Into `idox_creds`
- **No public PII storage on-chain.**
- **No separate minting portal** until adoption warrants splitting it out of `idox.studio`.
