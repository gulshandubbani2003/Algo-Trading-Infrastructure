#!/bin/bash
set -e

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env rr
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"

# Load ecrpush/.env so values are centralized
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
if [ -f "$SCRIPT_DIR/.env" ]; then
  set -a
  . "$SCRIPT_DIR/.env"
  set +a
fi

# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (dont let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Step 1: Read GitHub PAT Token from env
if [ -z "${GH_PAT_TOKEN:-}" ]; then
  echo "❌ GH_PAT_TOKEN is not set. Add it to your root .env or export it before running."
  exit 1
fi

# If parent script provided AWS_ACCOUNT_ID, restore it (dont let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Step 2: Clone repo branch (main or default)
if [ -d "Tusta-Backend-Fastapi" ]; then
  echo "Repo already exists. Removing old copy..."
  rm -rf Tusta-Backend-Fastapi
fi

# If parent script provided AWS_ACCOUNT_ID, restore it (dont let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

git clone -b dev https://$GH_PAT_TOKEN@github.com/hemangmonga/Tusta-Backend-Fastapi.git
cd Tusta-Backend-Fastapi || exit 1

# Step 3: Create/Update .env file for FastAPI
cat > .env <<EOL
# AWS Configuration
AWS_ACCESS_KEY_ID=${AWS_ACCESS_KEY_ID}
AWS_SECRET_ACCESS_KEY=${AWS_SECRET_ACCESS_KEY}
AWS_REGION=${AWS_REGION}
S3_BUCKET_NAME=${S3_BUCKET_NAME}

# Redis Configuration
REDIS_HOST=${REDIS_HOST}
REDIS_PORT=${REDIS_PORT}
REDIS_PASSWORD=${REDIS_PASSWORD}
REDIS_USERNAME=default
REDIS_DB=${REDIS_DB:-0}
BASE_URL=${BASE_URL}
# Server Configuration
HOST=0.0.0.0
PORT=8000

# API Configuration
API_VERSION=v2
API_PREFIX=chart

# Timezone
TIMEZONE=Asia/Kolkata

# Logging
LOG_LEVEL=INFO
EOL

echo ".env file created for FastAPI ✅"

unset AWS_ACCESS_KEY_ID
unset AWS_SECRET_ACCESS_KEY
unset AWS_SESSION_TOKEN


# Step 4: Get AWS Account ID from env or prompt
if [ -z "${USER_AWS_ACCOUNT_ID:-}" ]; then
  read -p "Enter your AWS_ACCOUNT_ID: " USER_AWS_ACCOUNT_ID
  if [ -z "$USER_AWS_ACCOUNT_ID" ]; then
    echo "❌ AWS_ACCOUNT_ID is required!"
    exit 1
  fi
fi

# If parent script provided AWS_ACCOUNT_ID, restore it (dont let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Replace inside push_to_ecr.sh with the proper format
sed -i.bak "s|^AWS_ACCOUNT_ID=.*|AWS_ACCOUNT_ID=\${AWS_ACCOUNT_ID:-$USER_AWS_ACCOUNT_ID}|" push_to_ecr.sh

# Step 5: Run push_to_ecr.sh
chmod +x push_to_ecr.sh
./push_to_ecr.sh
