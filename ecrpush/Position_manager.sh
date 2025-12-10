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

# === Step 1: Read GitHub PAT Token from env ===
if [ -z "${GH_PAT_TOKEN:-}" ]; then
  echo "❌ GH_PAT_TOKEN is not set. Add it to your root .env or export it before running."
  exit 1
fi

# === Step 2: Clone repo ===
if [ -d "Tusta-Position-Manager-Microservices" ]; then
  echo "Repo already exists. Removing old copy..."
  rm -rf Tusta-Position-Manager-Microservices
fi
docker image prune -a -f
docker system prune -af --volumes

echo "Cloning repo..."
git clone -b dev https://$GH_PAT_TOKEN@github.com/hemangmonga/Tusta-Position-Manager-Microservices.git
cd Tusta-Position-Manager-Microservices || exit 1

# === Step 3: Get PostgreSQL details (env or prompt) ===
if [ -z "${PG_HOST:-}" ]; then read -p "Enter PostgreSQL Host: " PG_HOST; fi
if [ -z "${PG_DB:-}" ]; then read -p "Enter PostgreSQL Database: " PG_DB; fi
if [ -z "${PG_USER:-}" ]; then read -p "Enter PostgreSQL Username: " PG_USER; fi
if [ -z "${PG_PASSWORD:-}" ]; then read -sp "Enter PostgreSQL Password: " PG_PASSWORD; echo ""; fi

DATABASE_URL="postgresql://${PG_USER}:${PG_PASSWORD}@${PG_HOST}:5432/${PG_DB}"

# === Step 4: Update .env for service1 ===
cat > position-maintenance-service/.env <<EOL
# Database Configuration
PG_HOST=$PG_HOST
PG_PORT=5432
PG_DB=$PG_DB
PG_USER=$PG_USER
PG_PASSWORD=$PG_PASSWORD
BASE_URL=${BASE_URL}
# Redis Configuration
REDIS_HOST=${REDIS_HOST}
REDIS_PORT=${REDIS_PORT}
REDIS_USERNAME=default
REDIS_PASSWORD=${REDIS_PASSWORD}
REDIS_DB=${REDIS_DB:-0}

# Service Configuration
SERVICE_PORT=3001
LOG_LEVEL=info
EOL

# === Step 5: Update .env for service2 ===
cat > service2-webhook-strategies/.env <<EOL
# Redis Configuration
REDIS_USERNAME=default
REDIS_HOST=${REDIS_HOST}
REDIS_PORT=${REDIS_PORT}
REDIS_PASSWORD=${REDIS_PASSWORD}
REDIS_DB=${REDIS_DB:-0}
BASE_URL=${BASE_URL}
# PostgreSQL Database Configuration
PG_HOST=$PG_HOST
PG_PORT=5432
PG_DB=$PG_DB
PG_USER=$PG_USER
PG_PASSWORD=$PG_PASSWORD

# Service Configuration
SERVICE_PORT=3002
LOG_LEVEL=info
EOL

# === Step 6: Update .env for service3 ===
cat > service3-tg-sl-monitoring/.env <<EOL
# TG/SL Monitoring Service Configuration
MAX_POSITIONS_PER_INSTANCE=50
WORKER_COUNT=2
HEARTBEAT_INTERVAL=30000
MONITORING_INTERVAL=1000
BASE_URL=${BASE_URL}
# API Configuration
API_URL=${API_URL}

# Redis Configuration
REDIS_HOST=${REDIS_HOST}
REDIS_PORT=${REDIS_PORT}
REDIS_PASSWORD=${REDIS_PASSWORD}

# Database Configuration
DATABASE_URL=$DATABASE_URL
EOL

echo "✅ All .env files updated successfully!"

unset AWS_ACCESS_KEY_ID
unset AWS_SECRET_ACCESS_KEY
unset AWS_SESSION_TOKEN

# === Step 7: Get AWS Account ID (use what we have or prompt) ===
if [ -z "${AWS_ACCOUNT_ID:-}" ] && [ -z "${USER_AWS_ACCOUNT_ID:-}" ]; then
  read -p "Enter your AWS_ACCOUNT_ID: " USER_AWS_ACCOUNT_ID
  if [ -z "$USER_AWS_ACCOUNT_ID" ]; then
    echo "❌ AWS_ACCOUNT_ID is required!"
    exit 1
  fi
  AWS_ACCOUNT_ID="$USER_AWS_ACCOUNT_ID"
elif [ -n "${USER_AWS_ACCOUNT_ID:-}" ] && [ -z "${AWS_ACCOUNT_ID:-}" ]; then
  AWS_ACCOUNT_ID="$USER_AWS_ACCOUNT_ID"
fi

echo "ℹ️  Using AWS_ACCOUNT_ID: $AWS_ACCOUNT_ID"

# === Step 8: Update push_to_ecr.sh ===
if [ -f push_to_ecr.sh ]; then
  sed -i.bak "s|^AWS_ACCOUNT_ID=.*|AWS_ACCOUNT_ID=\${AWS_ACCOUNT_ID:-$AWS_ACCOUNT_ID}|" push_to_ecr.sh
  echo "✅ AWS_ACCOUNT_ID updated in push_to_ecr.sh"
else
  echo "⚠️ push_to_ecr.sh not found!"
fi

chmod +x push_to_ecr.sh
./push_to_ecr.sh
