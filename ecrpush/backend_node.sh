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

# Step 2: Get DATABASE_URL from env or prompt
if [ -z "${USER_DATABASE_URL:-${DATABASE_URL:-}}" ]; then
  read -p "Enter your DATABASE_URL: " USER_DATABASE_URL
else
  USER_DATABASE_URL="${USER_DATABASE_URL:-$DATABASE_URL}"
fi

# If parent script provided AWS_ACCOUNT_ID, restore it (dont let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Step 3: Clone repo branch client
if [ -d "Tusta-Backend-Node" ]; then
  echo "Repo already exists. Removing old copy..."
  rm -rf Tusta-Backend-Node
fi

# If parent script provided AWS_ACCOUNT_ID, restore it (dont let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

docker image prune -a -f
docker system prune -af --volumes

git clone -b dev https://$GH_PAT_TOKEN@github.com/hemangmonga/Tusta-Backend-Node.git
cd Tusta-Backend-Node || exit 1

# CRITICAL FIX: Force pull latest changes to get our GitHub token fix
echo "Pulling latest changes with GitHub token fix..."
git fetch origin
git reset --hard origin/dev

# CRITICAL FIX: Update package.json with GitHub token for private dependency
echo "🔧 Updating package.json with GitHub token fix..."
# Check what's currently in package.json
echo "Current tusta-broker-manager dependency:"
grep "tusta-broker-manager" package.json || echo "Not found in package.json"

# Replace any format of the tusta-broker-manager dependency with GitHub token from environment
if [ -z "${GITHUB_TOKEN:-}" ]; then
    echo "Error: GITHUB_TOKEN environment variable is required for private repository access"
    exit 1
fi
sed -i "s|\"tusta-broker-manager\": \".*\"|\"tusta-broker-manager\": \"git+https://${GITHUB_TOKEN}@github.com/${GITHUB_ORG:-your-github-org}/Tusta_Broker_Manager.git\"|g" package.json

# Verify the change
echo "Updated tusta-broker-manager dependency:"
grep "tusta-broker-manager" package.json || echo "Still not found in package.json"

# Create .npmrc to suppress engine warnings
echo "🔧 Creating .npmrc to suppress engine warnings..."
echo "engine-strict=false" > .npmrc

# CRITICAL FIX: Configure git to use HTTPS instead of SSH
echo "🔧 Configuring git to use HTTPS instead of SSH..."
git config --global url."https://github.com/".insteadOf "git@github.com:"
git config --global url."https://".insteadOf "git@"
git config --global url."https://github.com/".insteadOf "ssh://git@github.com/"

# Clear npm cache to remove any cached SSH URLs
echo "🔧 Clearing npm cache..."
npm cache clean --force

# Remove any existing node_modules to force fresh install
echo "🔧 Removing existing node_modules..."
rm -rf node_modules package-lock.json

# Set git environment variables to force HTTPS
export GIT_TERMINAL_PROMPT=0
export GIT_CONFIG_GLOBAL=/dev/null

# Verify git config is working
echo "🔍 Verifying git configuration..."
git config --global --get url.https://github.com/.insteadof || echo "No config found"
git config --global --get url.https://.insteadof || echo "No config found"

# CRITICAL FIX: Manually install the private dependency first
echo "🔧 Manually installing tusta-broker-manager with HTTPS..."
if [ -z "${GITHUB_TOKEN:-}" ]; then
    echo "Error: GITHUB_TOKEN environment variable is required for private repository access"
    exit 1
fi
npm install --engine-strict=false --no-audit --no-fund "git+https://${GITHUB_TOKEN}@github.com/${GITHUB_ORG:-your-github-org}/Tusta_Broker_Manager.git"

# Set environment variables for installation
export PUPPETEER_SKIP_DOWNLOAD=true
export NODE_ENV=production

# Install dependencies with all fixes (including dev dependencies for build)
echo "🔄 Installing dependencies with fixes..."
npm install --engine-strict=false --no-audit --no-fund

# Step 4: Create/Update .env file
cat > .env <<EOL

OPENAI_API_KEY=${OPENAI_API_KEY}

AWS_ACCESS_KEY_ID=${AWS_ACCESS_KEY_ID}
AWS_SECRET_ACCESS_KEY=${AWS_SECRET_ACCESS_KEY}
AWS_REGION=${AWS_REGION}


BASE_URL=${BASE_URL}
API_KEY=${API_KEY}
ANGEL_USERNAME=${ANGEL_USERNAME}  
PASSWORD=${PASSWORD}
TOTP=${TOTP}

REDIS_HOST=${REDIS_HOST}
REDIS_PORT=${REDIS_PORT}
REDIS_PASSWORD=${REDIS_PASSWORD}

S3_BUCKET_NAME=${S3_BUCKET_NAME}



KOTAK_CONSUMER_KEY=${KOTAK_CONSUMER_KEY}
KOTAK_SECRET_KEY=${KOTAK_SECRET_KEY}
KOTAK_MPIN=${KOTAK_MPIN}
KOTAK_PHONE=${KOTAK_PHONE}
KOTAK_PWD=${KOTAK_PWD}

S3_USER_BUCKET_NAME=${S3_USER_BUCKET_NAME}

SQS_URL=${SQS_URL}
SQS_URL_DEV=${SQS_URL_DEV}
SQS_BACKTEST_URL_DEV=${SQS_BACKTEST_URL_DEV}
SQS_BACKTEST_URL=${SQS_BACKTEST_URL}
SQS_BACKTEST_OPTIMIZE_PARAM_URL=${SQS_BACKTEST_OPTIMIZE_PARAM_URL}
SQS_BACKTEST_OPTIMIZE_PARAM_URL_DEV=${SQS_BACKTEST_OPTIMIZE_PARAM_URL_DEV}
SQS_AI_URL=${SQS_AI_URL}
SQS_AI_URL_DEV=${SQS_AI_URL_DEV}
SQS_USER_LOGS_URL_DEV=${SQS_USER_LOGS_URL_DEV}
SQS_USER_LOGS_URL=${SQS_USER_LOGS_URL}



ACCESS_TOKEN_SECRET=${ACCESS_TOKEN_SECRET}
REFRESH_TOKEN_SECRET=${REFRESH_TOKEN_SECRET}

RECAPTCHA_SECRET_KEY=${RECAPTCHA_SECRET_KEY}

RAZORPAY_KEY_ID=${RAZORPAY_KEY_ID}
RAZORPAY_KEY_SECRET=${RAZORPAY_KEY_SECRET}

ENVIRONMENT=prod

DATABASE_URL=$USER_DATABASE_URL

TOKEN=${TOKEN}
PORT=3000

COOKIE_DOMAIN=${COOKIE_DOMAIN}
EOL

echo ".env file created with your DATABASE_URL ✅"



unset AWS_ACCESS_KEY_ID
unset AWS_SECRET_ACCESS_KEY
unset AWS_SESSION_TOKEN
unset AWS_PROFILE

# Step 5: Get AWS Account ID from env or prompt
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

# Replace inside deploy_ecr_mac.sh with the proper format
sed -i.bak "s|^AWS_ACCOUNT_ID=.*|AWS_ACCOUNT_ID=\${AWS_ACCOUNT_ID:-$USER_AWS_ACCOUNT_ID}|" deploy_ecr_mac.sh


# Step 6: Run deploy_ecr_mac.sh
chmod +x deploy_ecr_mac.sh
./deploy_ecr_mac.sh
