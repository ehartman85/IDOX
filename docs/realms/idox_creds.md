# Realm Spec: `idox_creds` (Verified Badges)

- **On-Chain Path:** `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox_creds`
- **Status:** `LIVE (gnoland-1 Mainnet)` · `LIVE (onyx-1)` · Phased Issuer upgrades staged locally in `~/IDOX/creds/`
- **Owner Portals:** `idox.studio` (Issuer Console + Request Verification) · Read-gated on `grants`, `launchpad`, and `dao`

---

## 1. Plain-English Purpose (For Everyday Users)
`idox_creds` is your **Verified Badge Wallet**. Instead of uploading your licenses or proving your track record from scratch on every job or grant, a trusted verifier confirms your credentials once and issues a **Verified Badge** directly to your wallet.

Badges are **non-transferable**—they cannot be sold, loaned, or sent to someone else. Sensitive paperwork (IDs, license PDFs, insurance certificates) never goes on the public blockchain; only the verified status, category, region, and expiration date are checked automatically when you claim a payout or enter a private room.

---

## 2. What Is Built & Verified

### Live on Mainnet (`gnoland-1`)
- **Non-Transferable Enforcement:** Standard transfer calls (`TransferFrom`, `SafeTransferFrom`) deterministically revert so badges stay bound to the verified person.
- **6 Supported Industry Domains:** `construction`, `equipment_fleet`, `clean_energy`, `trade_finance`, `commercial_credit`, `universal`.
- **8 Strict Roles:** `contractor`, `operator`, `inspector`, `auditor`, `underwriter`, `supplier`, `carrier`, `borrower` (unlisted roles revert on-chain).
- **Preset + Custom Badge Keys (`credType`):** Supports common presets (`gc_license`, `MASTER_ELEC`, `dot_carrier`, `dao_reviewer`) or any custom exact-match string.
- **Lifecycle Controls:** Issuance (`MintDomainCredential`), expiration tracking, renewal, instant revocation, selective-disclosure pointers (`DossierHash`, `X402Slug`), and cross-realm checks (`HasActiveCredential`).

### Staged Locally (`~/IDOX/creds/` — Next Upgrade, Not Yet on Mainnet)
- **Phased Issuer Delegation (`IssuerGrant`):** Lets `rootAdmin` delegate capped minting rights to vetted partner orgs or underwriters.
- **Governance Sign-Off Hook (`governanceRealm`):** Allows flipping issuance oversight to `dao_station`.
- **Role & Vertical Directory (`UpsertRole`, `ConfigureVertical`, `json/directory`):** Dynamic role/vertical toggle matrix wired to `web/portals.html`.

---

## 3. Remaining Work (Strict Checklist)
- [ ] **Hide Admin Mint Form from Regular Users on `idox.studio`:** Show a clean **"Request Verification"** button for normal wallets; auto-reveal the **Issuer Console** only when `adminAddr` is connected (or Demo Mode is on).
- [ ] **Grants & Launchpad Presets:** Add `dao_reviewer`, `grant_recipient`, and `launchpad_builder` to the quick-select dropdown in the Issuer Console.
- [ ] **Plain-English Custom Key Hint:** When an issuer selects *Custom Badge*, show a one-line reminder that project steps and private rooms must match that exact badge name.

---

## 4. Scope Lock — Do Not Build Into `idox_creds`
- **No public PII storage:** Never store raw names, SSNs, or license scans on-chain—keep documents off-chain behind hashed references.
- **No separate NFT minting portal yet (`mint.idox.studio`):** Keep badge issuance inside `idox.studio`'s wallet-aware Issuer Console until user volume justifies a standalone portal.
- **No on-chain KYC/x402 paywall rollout yet:** `X402Slug` hooks are already stored; defer live `x402` dossier monetization until post-v2.
