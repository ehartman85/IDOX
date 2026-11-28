#!/usr/bin/env bash
set -euo pipefail

KEY_NAME="${KEY_NAME:-devadmin}"
ADMIN_ADDR="${ADMIN_ADDR:-g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5}"
PKG_PATH="gno.land/r/edwin/idox"
REMOTE="127.0.0.1:26657"
CHAIN_ID="dev"
GAS_FEE="1000000ugnot"
GAS_WANTED="10000000"

# Prompt once for gnokey passphrase (press Enter if blank)
read -r -s -p "Enter gnokey password for ${KEY_NAME}: " GNOKEY_PASS
echo ""

call_realm() {
  local func="$1"
  local send_coins="$2"
  shift 2

  local cmd=(
    gnokey maketx call
    -pkgpath "$PKG_PATH"
    -func "$func"
    -gas-fee "$GAS_FEE"
    -gas-wanted "$GAS_WANTED"
    -broadcast
    -chainid "$CHAIN_ID"
    -remote "$REMOTE"
    -insecure-password-stdin
  )

  if [[ -n "$send_coins" ]]; then
    cmd+=(-send "$send_coins")
  fi

  for arg in "$@"; do
    cmd+=(-args "$arg")
  done

  cmd+=("$KEY_NAME")

  printf '%s\n' "$GNOKEY_PASS" | "${cmd[@]}"
}

echo "=== 1/6 Configuring Guardrail Policy ==="
call_realm "SetGuardrailPolicy" "" \
  "$ADMIN_ADDR" \
  "50000000" \
  "150000000" \
  "10" \
  "true" \
  "false"

echo "=== 2/6 Issuing Builder Badge (gc_license) ==="
call_realm "IssueBadge" "" \
  "$ADMIN_ADDR" \
  "EdwinBuilds" \
  "gc_license" \
  "Licensed General Contractor"

echo "=== 3/6 Creating Funded 70 GNOT RWA Rehab Vault via CreateVaultCSV ==="
CREATE_OUT="$(
  call_realm "CreateVaultCSV" "70000000ugnot" \
    "Alachua Rental Rehab & Bath Addition" \
    "$ADMIN_ADDR" \
    "Tranche 1: Framing & Dry-In|Tranche 2: Rough Electrical" \
    "gc_license|electrical_master" \
    "30000000|40000000"
)"
echo "$CREATE_OUT"

VAULT_ID="$(printf '%s\n' "$CREATE_OUT" | grep -Eo '\([0-9]+ uint64\)' | grep -Eo '[0-9]+' | head -n 1 || true)"
VAULT_ID="${VAULT_ID:-1}"
echo "-> Detected Vault ID: ${VAULT_ID}"

echo "=== 4/6 Submitting Proof for Tranche 0 (Framing & Dry-In) ==="
call_realm "SubmitProof" "" \
  "$VAULT_ID" \
  "0" \
  "ipfs://QmFramingInspectionPassedHash123"

echo "=== 5/6 Submitting Proof for Tranche 1 (Rough Electrical) ==="
call_realm "SubmitProof" "" \
  "$VAULT_ID" \
  "1" \
  "ipfs://QmElectricalPanelPhotoHash456"

echo "=== 6/6 Executing AI Audit & Payout Release for Tranche 0 (30 GNOT) ==="
call_realm "AIAuditAndRelease" "" \
  "$VAULT_ID" \
  "0" \
  "Verified framing inspection hash & active gc_license"

echo ""
echo "Seed complete for Vault #${VAULT_ID}."
echo "  Dashboard: http://127.0.0.1:8888/r/edwin/idox"
echo "  Builder:   http://127.0.0.1:8888/r/edwin/idox:builder/${ADMIN_ADDR}"
echo "  Help/CLI:  http://127.0.0.1:8888/r/edwin/idox\$help"
