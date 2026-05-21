#!/usr/bin/env bash
set -euo pipefail

HOOKS_DIR=".git/hooks"
mkdir -p "$HOOKS_DIR"

cat > "$HOOKS_DIR/pre-commit" <<'HOOK'
#!/usr/bin/env bash
set -euo pipefail

echo "Running pre-commit checks..."

# Check Terraform formatting
echo "  Checking terraform fmt..."
if ! terraform fmt -check -recursive; then
  echo "  FAIL: Terraform files need formatting. Run: terraform fmt -recursive"
  exit 1
fi

# Validate Terraform
echo "  Running terraform validate..."
if ! terraform validate; then
  echo "  FAIL: Terraform validation failed. Run: terraform validate"
  exit 1
fi

# Run convention checks
echo "  Running convention checks..."
SCRIPT_DIR="$(git rev-parse --show-toplevel)/scripts/validate-conventions.sh"

if [ ! -f "$SCRIPT_DIR" ]; then
  echo "  FAIL: Convention check script not found at $SCRIPT_DIR"
  exit 1
fi

if [ ! -x "$SCRIPT_DIR" ]; then
  echo "  FAIL: Convention check script is not executable. Run: chmod +x $SCRIPT_DIR"
  exit 1
fi

if ! "$SCRIPT_DIR"; then
  echo "  FAIL: Convention checks failed. Run: ./scripts/validate-conventions.sh"
  exit 1
fi

echo "All pre-commit checks passed!"
HOOK

chmod +x "$HOOKS_DIR/pre-commit"
echo "Pre-commit hook installed successfully."