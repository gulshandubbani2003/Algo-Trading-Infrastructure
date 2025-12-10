#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
PUSH_DIR="${ROOT_DIR}/ecrpush"

if [ ! -d "$PUSH_DIR" ]; then
  echo "Directory not found: $PUSH_DIR"
  exit 1
fi

# Load root .env if present and export variables
if [ -f "${ROOT_DIR}/.env" ]; then
  set -a
  . "${ROOT_DIR}/.env"
  set +a
fi

# Prefill USER_AWS_ACCOUNT_ID from AWS_ACCOUNT_ID if available
USER_AWS_ACCOUNT_ID="${USER_AWS_ACCOUNT_ID:-${AWS_ACCOUNT_ID:-}}"
# Ensure AWS_ACCOUNT_ID is also set for the push scripts
AWS_ACCOUNT_ID="${USER_AWS_ACCOUNT_ID}"

# Prompt only for missing values
[ -n "${PG_HOST:-}" ] || read -p "Enter PG_HOST: " PG_HOST
[ -n "${PG_DB:-}" ] || read -p "Enter PG_DB: " PG_DB
if [ -z "${PG_PASSWORD:-}" ]; then
  read -sp "Enter PG_PASSWORD: " PG_PASSWORD; echo
fi
[ -n "${USER_AWS_ACCOUNT_ID:-}" ] || read -p "Enter your AWS_ACCOUNT_ID: " USER_AWS_ACCOUNT_ID
if [ -z "${DATABASE_URL:-}" ]; then
  read -p "Enter your DATABASE_URL (press Enter to skip if not needed): " DATABASE_URL || true
fi

# Sync PG_HOST from root .env into ecrpush/.env before pushing
if [ -f "${ROOT_DIR}/.env" ]; then
    ROOT_PG_HOST=$(grep -E '^PG_HOST=' "${ROOT_DIR}/.env" | sed 's/^PG_HOST=//') || true
    if [ -n "${ROOT_PG_HOST:-}" ]; then
        if [ -f "${PUSH_DIR}/.env" ]; then
            # Escape sed-sensitive characters in value
            ESCAPED_ROOT_PG_HOST=$(printf '%s' "$ROOT_PG_HOST" | sed -e 's/[\\/&]/\\\\&/g')
            if grep -q '^PG_HOST=' "${PUSH_DIR}/.env"; then
                # Portable in-place update (works on Linux and macOS)
                tmpfile="$(mktemp)"
                sed "s/^PG_HOST=.*/PG_HOST=${ESCAPED_ROOT_PG_HOST}/" "${PUSH_DIR}/.env" > "$tmpfile" && mv "$tmpfile" "${PUSH_DIR}/.env"
            else
                echo "PG_HOST=${ROOT_PG_HOST}" >> "${PUSH_DIR}/.env"
            fi
            echo "✅ Updated ecrpush/.env PG_HOST from root .env"
        else
            echo "⚠  ecrpush/.env not found; skipping PG_HOST sync"
        fi
    else
        echo "⚠  PG_HOST not set in root .env; skipping PG_HOST sync"
    fi
else
    echo "⚠  Root .env not found; skipping PG_HOST sync"
fi

# Export for child scripts
export PG_HOST PG_DB PG_PASSWORD USER_AWS_ACCOUNT_ID AWS_ACCOUNT_ID
[ -n "${DATABASE_URL:-}" ] && export DATABASE_URL USER_DATABASE_URL="${USER_DATABASE_URL:-$DATABASE_URL}"

cd "$PUSH_DIR"
#test
# POSIX-compatible iteration (no mapfile)
find . -maxdepth 1 -type f -name "*.sh" -print | sort | while IFS= read -r path; do
  script="$(basename "$path")"
  case "$script" in
    README*|readme*) continue ;;
  esac

  echo "========================================"
  echo "Running: $script"
  echo "========================================"

  chmod +x "$script"
  "./$script"
done

echo "All ecrpush scripts executed successfully."