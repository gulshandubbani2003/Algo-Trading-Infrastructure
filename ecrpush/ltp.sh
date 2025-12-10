#!/bin/bash
set -e

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"

# Load environment variables in the correct order:
# 1. First load ecrpush/.env as base template
# 2. Then override with root/.env values (latest/current values)
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PARENT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

# Step 1: Load base template from ecrpush/.env
if [ -f "$SCRIPT_DIR/.env" ]; then
  set -a
  . "$SCRIPT_DIR/.env"
  set +a
  echo "ℹ  Loaded base template from $SCRIPT_DIR/.env"
fi

# Step 2: Override with current values from root/.env
if [ -f "$PARENT_DIR/.env" ]; then
  set -a
  . "$PARENT_DIR/.env"
  set +a
  echo "ℹ  Override with current values from $PARENT_DIR/.env"
else
  echo "⚠  No root .env file found at $PARENT_DIR/.env"
fi

# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"


# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"

set -e




# === Step 2: Clone repo ===
if [ -d "Tusta-LTP-Websocket" ]; then
  echo "Repo already exists. Removing old copy..."
  rm -rf Tusta-LTP-Websocket
fi

docker image prune -a -f
docker system prune -af --volumes

echo "Cloning Tusta-LTP-Websocket repo..."
git clone -b dev-smc https://b-keyuar-client:${GH_PAT_TOKEN}@github.com/hemangmonga/Tusta-LTP-Websocket.git
cd Tusta-LTP-Websocket || exit 1

# Step 2: Use env vars if provided by runner; otherwise prompt
if [ -z "${PG_HOST:-}" ]; then read -p "Enter PostgreSQL Host: " PG_HOST; fi
if [ -z "${PG_DB:-}" ]; then read -p "Enter PostgreSQL Database: " PG_DB; fi
if [ -z "${PG_USER:-}" ]; then read -p "Enter PostgreSQL Username: " PG_USER; fi
if [ -z "${PG_PASSWORD:-}" ]; then read -sp "Enter PostgreSQL Password: " PG_PASSWORD; echo; fi

DATABASE_URL="postgresql://${PG_USER}:${PG_PASSWORD}@${PG_HOST}:5432/${PG_DB}"

# Static Redis values from env (fallbacks set in ecrpush/.env)
REDIS_HOST="${REDIS_HOST}"
REDIS_PORT="${REDIS_PORT}"
REDIS_PASSWORD="${REDIS_PASSWORD}"
REDIS_DB="${REDIS_DB:-0}"



# === Step 3: Create .env files for all 3 services ===

# Create root .env file (for apt-ltp-main)
cat > .env <<EOL
TRADEBULLS_WS_URL=${TRADEBULLS_WS_URL}
TRADEBULLS_TOKEN=${TRADEBULLS_TOKEN}
TRADEBULLS_USER=${TRADEBULLS_USER}
TRADEBULLS_X_API_KEY=${TRADEBULLS_X_API_KEY}
TRADEBULLS_API_KEY=${TRADEBULLS_API_KEY}
BASE_URL=${BASE_URL}
EQ_API_URL=${EQ_API_URL}
FNO_API_URL=${FNO_API_URL}
X_API_KEY=${X_API_KEY}
API_KEY=${API_KEY}
AUTH_TOKEN=${AUTH_TOKEN}

TARGET_EQ_TOKENS=38390,38396
BROKER=smcodin
S3_BUCKET_NAME=${LTP_S3_BUCKET_NAME}

AWS_ACCESS_KEY_ID=${AWS_ACCESS_KEY_ID}
AWS_SECRET_ACCESS_KEY=${AWS_SECRET_ACCESS_KEY}
AWS_REGION=${AWS_REGION}

REDIS_URL=redis://${REDIS_USERNAME}:Tustaredis123@${REDIS_HOST}:${REDIS_PORT}

REDIS_HOST=${REDIS_HOST}
REDIS_PORT=${REDIS_PORT}
REDIS_PASSWORD=${REDIS_PASSWORD}
REDIS_USERNAME=${REDIS_USERNAME:-default}


PORT=3000

SMC_B2C_URL=${SMC_B2C_URL}
SMC_B2C_API_KEY=${SMC_B2C_API_KEY}
SMC_B2C_USER_ID=${SMC_B2C_USER_ID}
SMC_B2C_PASSWORD=${SMC_B2C_PASSWORD}
SMC_B2C_TOTP=${SMC_B2C_TOTP}

ENABLE_OPTIONS_ANALYTICS=true


TRADESMART_WS_URL=wss://v2api.tradesmartonline.in/NorenWSAPI/
TRADESMART_API_URL=https://v2api.tradesmartonline.in/NorenWClientTP/



SMC_B2C_MESSAGE_SOCKET=wss://socketio.odinwave.com:8443
SMC_B2C_BROADCAST_SOCKET=wss://trade.smcindiaonline.com:4509
EOL

# Create .env file for Option-Data service
cat > Option-Data/.env <<EOL

REDIS_URL=redis://${REDIS_USERNAME}:Tustaredis123@${REDIS_HOST}:${REDIS_PORT}

REDIS_HOST=${REDIS_HOST}
REDIS_PORT=${REDIS_PORT}
REDIS_PASSWORD=${REDIS_PASSWORD}
REDIS_USERNAME=${REDIS_USERNAME:-default}
BASE_URL=${BASE_URL}

EOL

# Create .env file for websocket-server service
cat > websocket-server/.env <<EOL

ANGEL_API_KEY=${ANGEL_API_KEY}
ANGEL_USERNAME=${ANGEL_USERNAME}
ANGEL_PASSWORD=${ANGEL_PASSWORD}
ANGEL_TOTP=${ANGEL_TOTP}
BASE_URL=${BASE_URL}

FYERS_APP_ID=${FYERS_APP_ID}
FYERS_ACCESS_TOKEN=${FYERS_ACCESS_TOKEN}

REDIS_HOST=${REDIS_HOST}
REDIS_PORT=${REDIS_PORT}
REDIS_PASSWORD=${REDIS_PASSWORD}
REDIS_USERNAME=${REDIS_USERNAME:-default}
REDIS_DB=0
REDIS_URL=redis://${REDIS_USERNAME}:Tustaredis123@${REDIS_HOST}:${REDIS_PORT}

TELEGRAM_TOKEN=${TELEGRAM_TOKEN}
TELEGRAM_CHAT_ID=${TELEGRAM_CHAT_ID}

TOKEN_BASED_BROADCAST=true
ENABLE_CANDLE_UPDATES=true


PG_HOST=${PG_HOST}
PG_PORT=${PG_PORT}
PG_DB=${PG_DB}
PG_USER=${PG_USER}
PG_PASSWORD=${PG_PASSWORD}


PORT=${LTP_PORT}


EOL

echo "✅ All .env files created successfully!"
echo "  - Root .env (for apt-ltp-main)"
echo "  - Option-Data/.env (for apt-ltp-option-data)"
echo "  - websocket-server/.env (for tusta-ltp-websocket)"





unset AWS_ACCESS_KEY_ID
unset AWS_SECRET_ACCESS_KEY
unset AWS_SESSION_TOKEN

# === Step 5: Get AWS Account ID (env or prompt) ===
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

# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then 
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

echo "ℹ  Using AWS_ACCOUNT_ID: $AWS_ACCOUNT_ID"

# === Step 6: Update build_and_push_ecr.sh with AWS Account ID ===
if [ -f "scripts/build_and_push_ecr.sh" ]; then
  sed -i.bak "s|^AWS_ACCOUNT_ID=.*|AWS_ACCOUNT_ID=\$AWS_ACCOUNT_ID|" scripts/build_and_push_ecr.sh
  echo "✅ AWS_ACCOUNT_ID updated in scripts/build_and_push_ecr.sh"
    # Remove unnecessary './websocket-server' path usage
    if grep -q "./websocket-server" scripts/build_and_push_ecr.sh; then
      # Fix explicit Dockerfile path first
      sed -i.bak2 's#-f[[:space:]]\./websocket-server/Dockerfile#-f ./Dockerfile#g' scripts/build_and_push_ecr.sh
      # Then change build context to current directory
      sed -i.bak3 's#\./websocket-server#.#g' scripts/build_and_push_ecr.sh
      echo "🔧 Normalized build context to '.' and Dockerfile to './Dockerfile'"
    fi
else
  echo "⚠ scripts/build_and_push_ecr.sh not found!"
fi

# === Step 7: Run build_and_push_ecr.sh ===
echo "🚀 Running scripts/build_and_push_ecr.sh..."
chmod +x scripts/build_and_push_ecr.sh
./scripts/build_and_push_ecr.sh ap-south-1 $AWS_ACCOUNT_ID apt-ltp-main apt-ltp-option-data apt-ltp-websocket

echo "✅ LTP WebSocket deployment completed successfully!"