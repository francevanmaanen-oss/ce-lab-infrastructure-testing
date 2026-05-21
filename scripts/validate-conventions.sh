#!/usr/bin/env bash
set -euo pipefail

# Ensure GNU grep is available (install via: brew install grep)
if ! command -v ggrep &>/dev/null; then
  echo "ERROR: GNU grep (ggrep) not found. Run: brew install grep"
  exit 1
fi

ERRORS=0

echo "=== Convention Validation ==="
echo ""

# --- Check 1: Naming convention ---
echo "Checking naming conventions..."
RESOURCES=$(ggrep -n 'resource "' *.tf | ggrep -v '#' || true)

while IFS= read -r line; do
  [ -z "$line" ] && continue
  file=$(echo "$line" | cut -d: -f1)
  lineno=$(echo "$line" | cut -d: -f2)
  resource_name=$(echo "$line" | ggrep -oP '"[^"]+"\s+"\K[^"]+')

  if [[ ! "$resource_name" =~ ^[a-z][a-z0-9_]+$ ]]; then
    echo "  FAIL: $file:$lineno — resource name '$resource_name' must be lowercase with underscores"
    ERRORS=$((ERRORS + 1))
  fi
done <<< "$RESOURCES"

if [ "$ERRORS" -eq 0 ]; then
  echo "  PASS: All resource names follow conventions"
fi

# --- Check 2: Required tags ---
echo ""
echo "Checking required tags..."
REQUIRED_TAGS=("Name" "Environment" "ManagedBy")

for tag in "${REQUIRED_TAGS[@]}"; do
  TAGGED_RESOURCES=$(ggrep -c "resource \"aws_" *.tf || true)
  TAG_PRESENT=$(ggrep -c "\"$tag\"" *.tf || true)

  if [ "$TAG_PRESENT" -eq 0 ] && [ "$TAGGED_RESOURCES" -gt 0 ]; then
    echo "  FAIL: Required tag '$tag' not found in any resource"
    ERRORS=$((ERRORS + 1))
  else
    echo "  PASS: Tag '$tag' found"
  fi
done

# --- Check 3: Variable descriptions ---
echo ""
echo "Checking variable descriptions..."
VAR_BLOCKS=$(ggrep -c '^variable "' variables.tf || true)
VAR_DESCS=$(ggrep -c 'description' variables.tf || true)

if [ "$VAR_DESCS" -lt "$VAR_BLOCKS" ]; then
  echo "  FAIL: $((VAR_BLOCKS - VAR_DESCS)) variable(s) missing descriptions"
  ERRORS=$((ERRORS + 1))
else
  echo "  PASS: All $VAR_BLOCKS variables have descriptions"
fi

# --- Check 4: No hardcoded regions ---
echo ""
echo "Checking for hardcoded AWS regions..."
HARDCODED=$(ggrep -nP 'region\s*=\s*"[a-z]{2}-[a-z]+-\d"' *.tf | ggrep -v 'var\.' | ggrep -v '#' || true)

if [ -n "$HARDCODED" ]; then
  echo "  FAIL: Hardcoded region found:"
  echo "  $HARDCODED"
  ERRORS=$((ERRORS + 1))
else
  echo "  PASS: No hardcoded regions"
fi

# --- Summary ---
echo ""
echo "=== Results ==="
if [ "$ERRORS" -gt 0 ]; then
  echo "FAILED: $ERRORS convention violation(s) found"
  exit 1
else
  echo "PASSED: All convention checks passed"
  exit 0
fi