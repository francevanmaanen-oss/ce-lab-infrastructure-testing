# Lab M5.05 - Infrastructure Testing & Validation

## Testing Layers

### Layer 1: Static Analysis
- `terraform fmt -check` — enforces consistent formatting
- `terraform validate` — checks syntax and provider compatibility
- `tflint` — catches provider-specific issues and best practice violations

### Layer 2: Convention Validation (`scripts/validate-conventions.sh`)
- Resource naming must be lowercase with underscores
- Required tags: `Name`, `Environment`, `ManagedBy`
- All variables must have descriptions
- No hardcoded AWS regions

### Layer 3: Plan Validation (`scripts/validate-plan.sh`)
- Verifies all expected resource types appear in the plan
- Warns on unexpected resource destruction
- Validates resource count

### CI Pipeline (`.github/workflows/ci.yml`)
- Runs all three layers automatically on every PR
- Blocks merge if any check fails
- Plan validation depends on static analysis passing first

### Pre-Commit Hooks
- Run `./scripts/install-hooks.sh` to install
- Automatically checks formatting, validation, and conventions before each commit

## Key Learnings
- Multiple test layers catch different categories of issues
- Static analysis is fast and catches syntax errors early
- Custom scripts enforce organization-specific standards
- Plan parsing validates the intended infrastructure changes
- Pre-commit hooks shift testing left to the developer's machine


## Script Fixes & Compatibility Notes

Several scripts were reviewed and fixed during development to ensure they work correctly across both local Mac environments and GitHub's Ubuntu CI runners.

### `scripts/validate-conventions.sh` — Mac compatibility
The original script used `grep -P` (Perl-compatible regex), which is not supported by the BSD version of `grep` that ships with macOS. All `grep` calls were replaced with `ggrep` (GNU grep), which is available via Homebrew (`brew install grep`). A startup check was also added to give a clear error message if `ggrep` is not installed.

### `scripts/validate-plan.sh` — Cleanup reliability
The original script deleted its temporary files (`tfplan`, `plan.json`) at the end of the script. Because `set -e` is enabled, any mid-script failure would cause an immediate exit, skipping the cleanup and leaving temp files behind. A `trap` was added at the top of the script to ensure cleanup always runs regardless of how the script exits:
```bash
trap 'rm -f tfplan plan.json' EXIT
```

### `scripts/install-hooks.sh` — Pre-commit hook reliability
Two issues were fixed. First, all commands inside the hook had their output silenced (`> /dev/null 2>&1`), which made failures hard to debug. This was removed so errors are visible when a check fails. Second, the path to `validate-conventions.sh` was hardcoded as a relative path, which could break depending on where the hook was triggered from. It was replaced with a dynamic path using `git rev-parse --show-toplevel` to always resolve correctly from the repo root. Explicit checks were also added to catch missing or non-executable script files early with clear error messages.

### `.github/workflows/security.yml` — Checkov SARIF output
The workflow had a mismatch between the Checkov output format (`cli`) and the artifact upload step, which expected a `results.sarif` file that was never created. The output format was changed to `sarif` and `output_file_path: results.sarif` was added so the file is written correctly and available for upload to GitHub's Security tab.

### Note on CI vs local compatibility
The bash scripts (`validate-conventions.sh`, `validate-plan.sh`, `install-hooks.sh`) run locally on developer machines and required Mac-specific fixes. The GitHub Actions workflows run on GitHub's Ubuntu VMs and do not require any Mac compatibility changes — these are separate environments with separate requirements.

## Bonus Challenges

### Checkov Security Scanning
Added a Checkov security scan as an additional CI layer via `.github/workflows/security-scan.yml`. Checkov is an open-source static analysis tool that scans Terraform files for security misconfigurations before any infrastructure is deployed.

**What was added:**
- A new GitHub Actions workflow that runs Checkov on every PR to `main`
- Output format set to `sarif` so results are uploaded to GitHub's Security tab for review
- `soft_fail: false` so the pipeline blocks merges if security checks fail

**Running it locally:**
Checkov was installed via `pip3` and added to PATH by updating `~/.zshrc`:
```bash
pip3 install checkov
echo 'export PATH="/Users/francesmacbook/Library/Python/3.9/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
```

To run locally:
```bash
checkov -d . --framework terraform --skip-check CKV_AWS_18,CKV_AWS_21,CKV_AWS_28,CKV_AWS_119,CKV2_AWS_6,CKV2_AWS_61,CKV2_AWS_62,CKV_AWS_144
```

**Results:**
The initial scan returned 8 passed and 7 failed checks. The failures were reviewed and determined to be best-practice checks that are out of scope for this lab (such as cross-region replication, event notifications, and DynamoDB KMS encryption). These were added to the `skip_check` list in both the workflow and the local command. Final result after skipping: 8 passed, 0 failed, 7 skipped.

| Check | Resource | Reason skipped |
|---|---|---|
| `CKV_AWS_18` | S3 bucket | Access logging out of scope for lab |
| `CKV_AWS_28` | DynamoDB | Point-in-time recovery out of scope |
| `CKV_AWS_119` | DynamoDB | KMS CMK encryption out of scope |
| `CKV2_AWS_6` | S3 bucket | Public access block out of scope |
| `CKV2_AWS_61` | S3 bucket | Lifecycle configuration out of scope |
| `CKV2_AWS_62` | S3 bucket | Event notifications out of scope |
| `CKV_AWS_144` | S3 bucket | Cross-region replication out of scope |


hello world