# Realm Spec: `idox_appraisal` (Property & Asset History)

- **On-Chain Path:** `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox_appraisal`
- **Status:** `LIVE (gnoland-1 Mainnet — block 2330535)` · Seeded with `US-FL-ALACHUA-01234`
- **Owner Portal:** `idox.studio` (pending UI card) · Source: `ehartman85/IDOX/appraisal/`

## 1. Plain-English Purpose (For Everyday Users)
`idox_appraisal` is a permanent **"Carfax" for properties and real-world assets**. Every verified repair, inspection, and major upgrade is attached to the property's ID rather than a single owner's private file. When the property is sold or refinanced, the entire verified work history transfers cleanly to the new owner.

## 2. What Is Built & Verified (Live on Mainnet)
- **Location-Bound Passports:** Registers assets by `LocationID` and jurisdiction (`RegisterProperty`) with `ParcelHash` and `X402Slug` hooks for private off-chain inspection dossiers.
- **Ownership Transfers:** `TransferAppraisal` moves the verified work ledger to a new owner at closing or refinance without losing prior records.
- **Read Routes:** `Render("")` (public property directory) and `:property/{locationID}` (full verified spend and work-record timeline).
- **Live Seeded Entry:** `US-FL-ALACHUA-01234` (`US-FL-ALACHUA`) is live and queryable on `gnoland-1`.

## 3. Remaining Work (Strict Checklist)
- [x] **Add a Clean "Property History" Lookup Card on `idox.studio`:** Let users search by `LocationID` and view verified spend and records in plain English.
- [ ] **Log 1 Sample Work Record on `US-FL-ALACHUA-01234`:** So visitors see a populated timeline instead of `0 ugnot / 0 records`.

## 4. Scope Lock — Do Not Build Into `idox_appraisal`
- **No raw personal info, deeds, or inspection PDFs on-chain** — keep private files off-chain behind hashed references.
- **No live `x402` pay-per-dossier paywall yet** — `X402Slug` hooks stay dormant until post-v2.
- **No escrow payouts (`idox`) or credit pools (`idox_pools`) inside this realm.**
