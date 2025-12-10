#!/bin/bash
set -euo pipefail

# ===========================
# Paths
# ===========================
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
PUSH_DIR="${ROOT_DIR}/ecrpush"

if [ ! -d "$PUSH_DIR" ]; then
  echo "❌ Directory not found: $PUSH_DIR"
  exit 1
fi

# ===========================
# Load root .env if present
# ===========================
if [ -f "${ROOT_DIR}/.env" ]; then
  echo "🔑 Loading root .env..."
  set -a
  . "${ROOT_DIR}/.env"
  set +a
fi

# ===========================
# Prefill or prompt for variables
# ===========================
USER_AWS_ACCOUNT_ID="${USER_AWS_ACCOUNT_ID:-${AWS_ACCOUNT_ID:-}}"

[ -n "${PG_HOST:-}" ] || read -p "Enter PG_HOST: " PG_HOST
[ -n "${PG_DB:-}" ] || read -p "Enter PG_DB: " PG_DB
if [ -z "${PG_PASSWORD:-}" ]; then
  read -sp "Enter PG_PASSWORD: " PG_PASSWORD
  echo
fi
[ -n "${USER_AWS_ACCOUNT_ID:-}" ] || read -p "Enter your AWS_ACCOUNT_ID: " USER_AWS_ACCOUNT_ID
if [ -z "${DATABASE_URL:-}" ]; then
  read -p "Enter your DATABASE_URL (press Enter to skip if not needed): " DATABASE_URL || true
fi

# Export for child scripts
export PG_HOST PG_DB PG_PASSWORD USER_AWS_ACCOUNT_ID
[ -n "${DATABASE_URL:-}" ] && export DATABASE_URL USER_DATABASE_URL="${USER_DATABASE_URL:-$DATABASE_URL}"

# ===========================
# Go to ecrpush directory
# ===========================
cd "$PUSH_DIR"

# ===========================
# Ensure AWS uses correct account and unset keys if using IAM role
# ===========================
unset AWS_ACCESS_KEY_ID
unset AWS_SECRET_ACCESS_KEY
unset AWS_SESSION_TOKEN
unset AWS_PROFILE

# ===========================
# Iterate over all .sh scripts in ecrpush
# ===========================
find . -maxdepth 1 -type f -name "*.sh" | sort | while IFS= read -r path; do
  script="$(basename "$path")"

  # Skip README files
  case "$script" in
    README*|readme*) continue ;;
  esac

  echo "========================================"
  echo "Running: $script"
  echo "========================================"

  # Ensure script is executable
  chmod +x "$script"

  # Force the script to use root AWS_ACCOUNT_ID
  sed -i.bak "s|^AWS_ACCOUNT_ID=.*|AWS_ACCOUNT_ID=${AWS_ACCOUNT_ID}|" "$script"

  # Run the script
  "./$script"
done

echo "✅ All ecrpush scripts executed successfully."
