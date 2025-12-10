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

# Step 1: Ensure GitHub token is provided via environment
if [ -z "${GH_PAT_TOKEN:-}" ]; then
  echo "❌ GH_PAT_TOKEN is not set. Add it to your root .env or export it before running."
  exit 1
fi

# If parent script provided AWS_ACCOUNT_ID, restore it (dont let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

docker image prune -a -f
docker system prune -af --volumes

echo "🔄 Cloning Tusta-Order-Manager repo..."
if [ -d "Tusta-Order-Manager" ]; then
  echo "Repo already exists. Removing old copy..."
  rm -rf Tusta-Order-Manager
fi

git clone -b dev https://b-keyuar-client:${GH_PAT_TOKEN}@github.com/hemangmonga/Tusta-Order-Manager.git

cd Tusta-Order-Manager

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

# Step 3: Update .env files in each service
update_env_file () {
  local service_dir=$1
  echo "🔧 Updating .env in $service_dir"
  cd "$service_dir"

  cat > .env <<EOL
DATABASE_URL="${DATABASE_URL}"
REDIS_HOST=${REDIS_HOST}
REDIS_PORT=${REDIS_PORT}
REDIS_PASSWORD=${REDIS_PASSWORD}
REDIS_DB=${REDIS_DB}
BASE_URL=${BASE_URL}
EOL

  cd ..
}

update_env_file "Active Users"
update_env_file "Position Update"
update_env_file "Web Socket Manager"

# Step 4: Use env var for AWS Account ID or prompt
if [ -z "${USER_AWS_ACCOUNT_ID:-}" ]; then read -p "Enter your AWS_ACCOUNT_ID: " USER_AWS_ACCOUNT_ID; fi

# Step 5: Update AWS Account ID inside push_ecr.sh
echo "🔧 Updating push_ecr.sh with AWS Account ID..."
sed -i.bak "s|^AWS_ACCOUNT_ID=.*|AWS_ACCOUNT_ID=\${AWS_ACCOUNT_ID:-$USER_AWS_ACCOUNT_ID}|" push_ecr.sh

# Step 6: Run push_ecr.sh
echo "🚀 Running ./push_ecr.sh..."
chmod +x push_ecr.sh
./push_ecr.sh
