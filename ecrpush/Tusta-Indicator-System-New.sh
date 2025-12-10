#!/bin/bash
set -e

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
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
set -e


# If parent script provided AWS_ACCOUNT_ID, restore it (dont let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# === Step 1: Read GitHub PAT Token from env ===
if [ -z "${GH_PAT_TOKEN:-}" ]; then
  echo "❌ GH_PAT_TOKEN is not set. Add it to your root .env or export it before running."
  exit 1
fi

# If parent script provided AWS_ACCOUNT_ID, restore it (dont let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# === Step 2: Clone repo ===
if [ -d "Tusta-Indicator-System-New" ]; then
  echo "Repo already exists. Removing old copy..."
  rm -rf Tusta-Indicator-System-New
fi

# If parent script provided AWS_ACCOUNT_ID, restore it (dont let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

echo "Cloning repo..."
git clone -b dev https://$GH_PAT_TOKEN@github.com/hemangmonga/Tusta-Indicator-System-New.git
cd Tusta-Indicator-System-New || exit 1

# === Step 3: Root .env ===
cat > .env <<EOL
REDIS_HOST=${REDIS_HOST}
REDIS_PORT=${REDIS_PORT}
REDIS_PASSWORD=${REDIS_PASSWORD}
REDIS_USERNAME=default
REDIS_DB=${REDIS_DB:-0}
BASE_URL=${BASE_URL}
# AWS Configuration
AWS_ACCESS_KEY_ID=${AWS_ACCESS_KEY_ID}
AWS_SECRET_ACCESS_KEY=${AWS_SECRET_ACCESS_KEY}
AWS_ACCOUNT_ID=${AWS_ACCOUNT_ID}
AWS_REGION=${AWS_REGION}
EOL

# === Step 4: market-data-service/.env ===
cat > market-data-service/.env <<EOL
REDIS_HOST=${REDIS_HOST}
REDIS_PORT=${REDIS_PORT}
REDIS_PASSWORD=${REDIS_PASSWORD}
BASE_URL=${BASE_URL}
SMC_BASE_URL=https://prod-openapi.smctradeonline.com/reports/chart/data
SMC_ENABLED=true
SMC_CSV_KEY=smc_odin_token_data.csv

# Binance Configuration
BINANCE_ENABLED=${BINANCE_ENABLED}
BINANCE_SYMBOLS=${BINANCE_SYMBOLS}

# Fyers Configuration


AWS_ACCOUNT_ID=${AWS_ACCOUNT_ID}
AWS_ACCESS_KEY_ID=${AWS_ACCESS_KEY_ID}
AWS_SECRET_ACCESS_KEY=${AWS_SECRET_ACCESS_KEY}
AWS_REGION=${AWS_REGION}
S3_ENABLED=true
S3_BUCKET_NAME=${INDICATOR_S3_BUCKET_NAME}
S3_MASTER_INSTRUMENT=${LTP_S3_BUCKET_NAME}
EOL

# === Step 5: strategy-loader/.env ===
cat > strategy-loader/.env <<EOL
AWS_ACCOUNT_ID=${AWS_ACCOUNT_ID}
AWS_REGION=${AWS_REGION}
TASK_EXECUTION_ROLE=ecsTaskExecutionRole

NODE_ENV=production

BASE_URL=${BASE_URL}

FIREBASE_SERVICE_ACCOUNT_KEY_PATH=${FIREBASE_SERVICE_ACCOUNT_KEY_PATH}
FIREBASE_PROJECT_ID=${FIREBASE_PROJECT_ID}
STRATEGIES_COLLECTION=${STRATEGIES_COLLECTION}
INDICATOR_LEGS_COLLECTION=${INDICATOR_LEGS_COLLECTION}

LOG_LEVEL=INFO
AWS_LOG_GROUP=/ecs/strategy-loader
EOL

# === Step 6: strategy-evaluator/.env ===
cat > strategy-evaluator/.env <<EOL
AWS_ACCOUNT_ID=${AWS_ACCOUNT_ID}
AWS_REGION=${AWS_REGION}
TASK_EXECUTION_ROLE=ecsTaskExecutionRole

NODE_ENV=production
REDIS_HOST=${REDIS_HOST}
REDIS_PORT=${REDIS_PORT}
REDIS_PASSWORD=${REDIS_PASSWORD}
SQS_QUEUE_URL=${SQS_URL}
BASE_URL=${BASE_URL}
AWS_LOG_GROUP=/ecs/strategy-evaluator
EOL

# === Step 7: strategy-preprocessor/.env ===
cat > strategy-preprocessor/.env <<EOL
AWS_ACCOUNT_ID=${AWS_ACCOUNT_ID}
AWS_REGION=${AWS_REGION}
TASK_EXECUTION_ROLE=ecsTaskExecutionRole
AWS_ACCESS_KEY_ID=${AWS_ACCESS_KEY_ID}
AWS_SECRET_ACCESS_KEY=${AWS_SECRET_ACCESS_KEY}
LOG_FORMAT=%(asctime)s - %(name)s - %(levelname)s - %(message)s
# Processing Configuration
NUM_CANDLES=10000
BATCH_SIZE=100
RETRY_ATTEMPTS=3
RETRY_DELAY=0.5
S3_ENABLED=true
S3_BUCKET_NAME=historical-data-tusta

NODE_ENV=production
REDIS_HOST=${REDIS_HOST}
REDIS_PORT=${REDIS_PORT}
REDIS_PASSWORD=${REDIS_PASSWORD}
LOG_LEVEL=INFO
BASE_URL=${BASE_URL}
AWS_LOG_GROUP=/ecs/strategy-preprocessor
EOL

echo "✅ All .env files created successfully!"

unset AWS_ACCESS_KEY_ID
unset AWS_SECRET_ACCESS_KEY
unset AWS_SESSION_TOKEN


# === Step 8: Get AWS Account ID (env or prompt) ===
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

# Update deploy_ecr.sh with entered account ID
if [ -f deploy_ecr.sh ]; then
  sed -i.bak "s|^ACCOUNT_ID=.*|ACCOUNT_ID=\"$AWS_ACCOUNT_ID\"|" deploy_ecr.sh
  echo "✅ AWS_ACCOUNT_ID updated in deploy_ecr.sh"
else
  echo "⚠️ deploy_ecr.sh not found!"
fi

# If parent script provided AWS_ACCOUNT_ID, restore it (dont let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# === Step 9: Run deploy_ecr.sh ===
chmod +x deploy_ecr.sh
./deploy_ecr.sh
