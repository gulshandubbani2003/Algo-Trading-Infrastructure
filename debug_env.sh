#!/bin/bash
set -euo pipefail

echo "=== DEBUG: Environment Variable Loading ==="

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
PUSH_DIR="${ROOT_DIR}/ecrpush"

echo "ROOT_DIR: $ROOT_DIR"
echo "PUSH_DIR: $PUSH_DIR"
echo

echo "=== Before loading root .env ==="
echo "AWS_ACCOUNT_ID: ${AWS_ACCOUNT_ID:-'(not set)'}"
echo "USER_AWS_ACCOUNT_ID: ${USER_AWS_ACCOUNT_ID:-'(not set)'}"
echo

# Load root .env if present
if [ -f "${ROOT_DIR}/.env" ]; then
  echo "=== Loading root .env ==="
  set -a
  . "${ROOT_DIR}/.env"
  set +a
  echo "AWS_ACCOUNT_ID after root .env: ${AWS_ACCOUNT_ID:-'(not set)'}"
  echo "USER_AWS_ACCOUNT_ID after root .env: ${USER_AWS_ACCOUNT_ID:-'(not set)'}"
else
  echo "Root .env not found!"
fi
echo

# Prefill USER_AWS_ACCOUNT_ID from AWS_ACCOUNT_ID if available
USER_AWS_ACCOUNT_ID="${USER_AWS_ACCOUNT_ID:-${AWS_ACCOUNT_ID:-}}"
echo "=== After prefilling USER_AWS_ACCOUNT_ID ==="
echo "AWS_ACCOUNT_ID: ${AWS_ACCOUNT_ID:-'(not set)'}"
echo "USER_AWS_ACCOUNT_ID: ${USER_AWS_ACCOUNT_ID:-'(not set)'}"
echo

# Ensure AWS_ACCOUNT_ID is also set for the push scripts
AWS_ACCOUNT_ID="${USER_AWS_ACCOUNT_ID}"
echo "=== After setting AWS_ACCOUNT_ID to USER_AWS_ACCOUNT_ID ==="
echo "AWS_ACCOUNT_ID: ${AWS_ACCOUNT_ID:-'(not set)'}"
echo "USER_AWS_ACCOUNT_ID: ${USER_AWS_ACCOUNT_ID:-'(not set)'}"
echo

echo "=== Final export values ==="
export PG_HOST PG_DB PG_PASSWORD USER_AWS_ACCOUNT_ID AWS_ACCOUNT_ID
echo "Exported AWS_ACCOUNT_ID: $AWS_ACCOUNT_ID"
echo "Exported USER_AWS_ACCOUNT_ID: $USER_AWS_ACCOUNT_ID"
echo

# Test what happens in the ecrpush directory
cd "$PUSH_DIR"
echo "=== Testing in ecrpush directory ==="
echo "Current directory: $(pwd)"

# Simulate what Position_manager.sh does
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
echo "SCRIPT_DIR: $SCRIPT_DIR"

if [ -f "$SCRIPT_DIR/.env" ]; then
  echo "=== Loading ecrpush/.env ==="
  echo "Before loading ecrpush/.env:"
  echo "  AWS_ACCOUNT_ID: $AWS_ACCOUNT_ID"
  
  set -a
  . "$SCRIPT_DIR/.env"
  set +a
  
  echo "After loading ecrpush/.env:"
  echo "  AWS_ACCOUNT_ID: $AWS_ACCOUNT_ID"
  echo "  USER_AWS_ACCOUNT_ID: $USER_AWS_ACCOUNT_ID"
fi

echo
echo "=== Final values that would be used ==="
echo "AWS_ACCOUNT_ID: $AWS_ACCOUNT_ID"
echo "USER_AWS_ACCOUNT_ID: $USER_AWS_ACCOUNT_ID"
