#!/usr/bin/env bash
set -euo pipefail

# One-click builder/pusher (Lambda-connected via latest tag)
# - Reads envs from ~/.deploy/client-order-execution.env if present; else prompts ONCE and saves
# - Uses current AWS config/credentials for ECR (no credential prompts)
# - Clones repo on first run; subsequently pulls latest
# - Builds linux/arm64 with --load and pushes :latest to ECR (no Lambda API calls)

require() { command -v "$1" >/dev/null 2>&1 || { echo "Missing $1. Install it and retry."; exit 1; }; }

CONFIG_DIR="$HOME/.deploy"
CONFIG_FILE="$CONFIG_DIR/client-prompt-lambda.env"

require aws
require docker
require git

# Disable any interactive Git prompts (e.g., username/password)
export GIT_TERMINAL_PROMPT=0

# Non-interactive defaults (no need to export each run)
AWS_REGION="ap-south-1"
ECR_REPO="client-prompt-lambda"
DOCKERFILE_PATH="Dockerfile"                              # relative to repo root
BUILD_CONTEXT="."                                         # relative to repo root
CLONE_DIR="Tusta-Prompt-Lambda-Python"                    # repo directory name

# Source repository; if CLONE_DIR="." we skip cloning
# Private clone using token from environment variable
if [ -z "${GITHUB_TOKEN:-}" ]; then
    echo "Error: GITHUB_TOKEN environment variable is required for private repository access"
    exit 1
fi
GIT_URL_AUTH="https://${GITHUB_TOKEN}@github.com/${GITHUB_ORG:-your-github-org}/Tusta-Prompt-Lambda-Python.git"
GIT_URL_PUBLIC="https://github.com/${GITHUB_ORG:-your-github-org}/Tusta-Prompt-Lambda-Python.git"

# Load envs if saved; else prompt and save for future runs
if [ -f "$CONFIG_FILE" ]; then
  # shellcheck disable=SC1090
  . "$CONFIG_FILE"
else
  mkdir -p "$CONFIG_DIR"
  echo "Enter ANTHROPIC_API_KEY: "
  read -r ANTHROPIC_API_KEY
  echo "Enter FIREBASE_CREDENTIALS_PATH (file path inside image or container): "
  read -r FIREBASE_CREDENTIALS_PATH
  echo "Enter GOOGLE_API_KEY: "
  read -r GOOGLE_API_KEY
  echo "Enter PORT [3000]: "
  read -r PORT
  PORT=${PORT:-3000}
  echo "Enter REDIS_DB [0]: "
  read -r REDIS_DB
  REDIS_DB=${REDIS_DB:-0}
  echo "Enter REDIS_HOST: "
  read -r REDIS_HOST
  echo "Enter REDIS_PASSWORD: "
  read -r REDIS_PASSWORD
  echo "Enter REDIS_PORT [6379]: "
  read -r REDIS_PORT
  REDIS_PORT=${REDIS_PORT:-6379}

  cat > "$CONFIG_FILE" <<EOF
ANTHROPIC_API_KEY=${ANTHROPIC_API_KEY}
FIREBASE_CREDENTIALS_PATH=${FIREBASE_CREDENTIALS_PATH}
GOOGLE_API_KEY=${GOOGLE_API_KEY}
PORT=${PORT}
REDIS_DB=${REDIS_DB}
REDIS_HOST=${REDIS_HOST}
REDIS_PASSWORD=${REDIS_PASSWORD}
REDIS_PORT=${REDIS_PORT}
EOF
  chmod 600 "$CONFIG_FILE"
fi

# Ensure required vars are present
for var_name in ANTHROPIC_API_KEY FIREBASE_CREDENTIALS_PATH GOOGLE_API_KEY PORT REDIS_DB REDIS_HOST REDIS_PASSWORD REDIS_PORT; do
  if [ -z "${!var_name:-}" ]; then
    echo "Missing required env: $var_name. Please edit $CONFIG_FILE and rerun." >&2
    exit 1
  fi
done

# ECR registry (target account) — derive from AWS_ACCOUNT_ID if not provided
if [ -z "${ECR_REGISTRY:-}" ]; then
  # Ensure we have AWS_ACCOUNT_ID; try to read from root .env if absent
  if [ -z "${AWS_ACCOUNT_ID:-}" ]; then
    SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
    PARENT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
    if [ -f "$PARENT_DIR/.env" ]; then
      AWS_ACCOUNT_ID="$(grep -E '^AWS_ACCOUNT_ID=' "$PARENT_DIR/.env" | tail -n1 | cut -d'=' -f2-)"
    fi
  fi
  if [ -z "${AWS_ACCOUNT_ID:-}" ]; then
    echo "❌ AWS_ACCOUNT_ID is not set and ECR_REGISTRY is not provided."
    echo "   Set AWS_ACCOUNT_ID in your environment or root .env, or set ECR_REGISTRY explicitly."
    exit 1
  fi
  ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.ap-south-1.amazonaws.com"
fi

# Ensure ECR repo exists using current AWS config
aws ecr describe-repositories --repository-names "$ECR_REPO" --region "$AWS_REGION" >/dev/null 2>&1 || \
aws ecr create-repository --repository-name "$ECR_REPO" --region "$AWS_REGION" >/dev/null

# ECR login (uses current AWS config)
aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$ECR_REGISTRY"

# Clone or update repository
if [ "$CLONE_DIR" != "." ]; then
  if [ -d "$CLONE_DIR/.git" ]; then
    echo "Repo exists. Pulling latest..."
    # Temporarily point origin to tokenized URL to avoid username prompts
    git -C "$CLONE_DIR" remote set-url origin "$GIT_URL_AUTH"
    # Ensure no credential helper interferes (force using URL token)
    git -C "$CLONE_DIR" config --local credential.helper ""
    git -C "$CLONE_DIR" fetch --all --prune
    git -C "$CLONE_DIR" checkout -q dev || true
    git -C "$CLONE_DIR" pull --ff-only || git -C "$CLONE_DIR" pull --rebase --autostash
    # Restore origin to tokenless public URL
    git -C "$CLONE_DIR" remote set-url origin "$GIT_URL_PUBLIC"
  else
    echo "Cloning repository..."
    git clone "$GIT_URL_AUTH" "$CLONE_DIR"
    # Remove token from the local repo's remote to avoid storing secrets
    (cd "$CLONE_DIR" && git remote set-url origin "$GIT_URL_PUBLIC")
  fi
fi
cd "$CLONE_DIR"

# Write .env with ONLY the requested keys
cat > .env <<EOF
ANTHROPIC_API_KEY=${ANTHROPIC_API_KEY}
FIREBASE_CREDENTIALS_PATH=${FIREBASE_CREDENTIALS_PATH}
GOOGLE_API_KEY=${GOOGLE_API_KEY}
PORT=${PORT}
REDIS_DB=${REDIS_DB}
REDIS_HOST=${REDIS_HOST}
REDIS_PASSWORD=${REDIS_PASSWORD}
REDIS_PORT=${REDIS_PORT}
EOF

IMAGE_TAG=latest
IMAGE_URI="${ECR_REGISTRY}/${ECR_REPO}:${IMAGE_TAG}"

# Build for ARM64 and load (Image artifact, not Image Index)
docker buildx build \
  --platform linux/arm64 \
  --provenance=false \
  --sbom=false \
  --load \
  --build-arg ANTHROPIC_API_KEY="$ANTHROPIC_API_KEY" \
  --build-arg FIREBASE_CREDENTIALS_PATH="$FIREBASE_CREDENTIALS_PATH" \
  --build-arg GOOGLE_API_KEY="$GOOGLE_API_KEY" \
  --build-arg PORT="$PORT" \
  --build-arg REDIS_DB="$REDIS_DB" \
  --build-arg REDIS_HOST="$REDIS_HOST" \
  --build-arg REDIS_PASSWORD="$REDIS_PASSWORD" \
  --build-arg REDIS_PORT="$REDIS_PORT" \
  -t "$ECR_REPO:$IMAGE_TAG" \
  -f "$DOCKERFILE_PATH" \
  "$BUILD_CONTEXT"

docker tag "$ECR_REPO:$IMAGE_TAG" "$IMAGE_URI"

# Push using current AWS config (already points to target account)
docker push "$IMAGE_URI"

echo "Done. Pushed: $IMAGE_URI"
