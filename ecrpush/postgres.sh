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


# If parent script provided AWS_ACCOUNT_ID, restore it (dont let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

if [ -z "${GH_PAT_TOKEN:-}" ]; then
  echo "❌ GH_PAT_TOKEN is not set. Add it to your root .env or export it before running."
  exit 1
fi

# If parent script provided AWS_ACCOUNT_ID, restore it (dont let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Clone repo
if [ -d "tusta-postgres-listeners" ]; then
  echo "Repo already exists. Removing old copy..."
  rm -rf tusta-postgres-listeners
fi

git clone -b dev https://$GH_PAT_TOKEN@github.com/hemangmonga/tusta-postgres-listeners.git
cd tusta-postgres-listeners

# Check if we're running in non-interactive mode (from parent script)
if [ -t 0 ]; then
  # Interactive mode - ask for DB details (single source of truth)
  if [ -z "${DB_HOST:-}" ]; then read -p "Enter DB_HOST: " DB_HOST; fi
  if [ -z "${DB_NAME:-}" ]; then read -p "Enter DB_NAME: " DB_NAME; fi
  if [ -z "${DB_USER:-}" ]; then read -p "Enter DB_USER: " DB_USER; fi
  if [ -z "${DB_PASSWORD:-}" ]; then read -sp "Enter DB_PASSWORD: " DB_PASSWORD; echo; fi
fi

# Always mirror PG_* to DB_* so both point to the same RDS you just entered
PG_HOST="$DB_HOST"
PG_DB="$DB_NAME"
PG_USER="$DB_USER"
PG_PASSWORD="$DB_PASSWORD"

# Function to update .env (Redis and PG/DB values)
update_env() {
  local dir=$1
  echo "Updating .env in $dir ..."
  cd "$dir"

  # Create .env file if it doesn't exist (include Redis and PG/DB keys)
  if [ ! -f ".env" ]; then
    echo "Creating .env file in $dir ..."
    cat > .env << EOF
REDIS_HOST=${REDIS_HOST}
REDIS_PORT=${REDIS_PORT}
REDIS_PASSWORD=${REDIS_PASSWORD}
REDIS_USERNAME=${REDIS_USERNAME:-default}
REDIS_DB=${REDIS_DB:-0}
DB_HOST=${DB_HOST}
DB_NAME=${DB_NAME}
DB_USER=${DB_USER}
DB_PASSWORD=${DB_PASSWORD}
PG_HOST=${PG_HOST}
PG_PORT=${PG_PORT:-5432}
PG_DB=${PG_DB}
PG_USER=${PG_USER}
PG_PASSWORD=${PG_PASSWORD}
BASE_URL=${BASE_URL}
EOF
  fi

  echo "---- Before update ----"
  cat .env

  # Replace Redis values
  if grep -q '^REDIS_HOST=' .env; then
    sed -i.bak "s/^REDIS_HOST=.*/REDIS_HOST=${REDIS_HOST}/" .env
  else
    echo "REDIS_HOST=${REDIS_HOST}" >> .env
  fi
  if grep -q '^REDIS_PORT=' .env; then
    sed -i.bak "s/^REDIS_PORT=.*/REDIS_PORT=${REDIS_PORT}/" .env
  else
    echo "REDIS_PORT=${REDIS_PORT}" >> .env
  fi
  if grep -q '^REDIS_PASSWORD=' .env; then
    sed -i.bak "s/^REDIS_PASSWORD=.*/REDIS_PASSWORD=${REDIS_PASSWORD}/" .env
  else
    echo "REDIS_PASSWORD=${REDIS_PASSWORD}" >> .env
  fi
  if grep -q '^REDIS_USERNAME=' .env; then
    sed -i.bak "s/^REDIS_USERNAME=.*/REDIS_USERNAME=${REDIS_USERNAME:-default}/" .env
  else
    echo "REDIS_USERNAME=${REDIS_USERNAME:-default}" >> .env
  fi
  if grep -q '^REDIS_DB=' .env; then
    sed -i.bak "s/^REDIS_DB=.*/REDIS_DB=${REDIS_DB:-0}/" .env
  else
    echo "REDIS_DB=${REDIS_DB:-0}" >> .env
  fi

  # Replace DB_* values
  if grep -q '^DB_HOST=' .env; then
    sed -i.bak "s/^DB_HOST=.*/DB_HOST=${DB_HOST}/" .env
  else
    echo "DB_HOST=${DB_HOST}" >> .env
  fi
  if grep -q '^DB_NAME=' .env; then
    sed -i.bak "s/^DB_NAME=.*/DB_NAME=${DB_NAME}/" .env
  else
    echo "DB_NAME=${DB_NAME}" >> .env
  fi
  if grep -q '^DB_USER=' .env; then
    sed -i.bak "s/^DB_USER=.*/DB_USER=${DB_USER}/" .env
  else
    echo "DB_USER=${DB_USER}" >> .env
  fi
  if grep -q '^DB_PASSWORD=' .env; then
    sed -i.bak "s/^DB_PASSWORD=.*/DB_PASSWORD=${DB_PASSWORD}/" .env
  else
    echo "DB_PASSWORD=${DB_PASSWORD}" >> .env
  fi

  # Replace PG_* values
  if grep -q '^PG_HOST=' .env; then
    sed -i.bak "s/^PG_HOST=.*/PG_HOST=${PG_HOST}/" .env
  else
    echo "PG_HOST=${PG_HOST}" >> .env
  fi
  if grep -q '^PG_PORT=' .env; then
    sed -i.bak "s/^PG_PORT=.*/PG_PORT=${PG_PORT:-5432}/" .env
  else
    echo "PG_PORT=${PG_PORT:-5432}" >> .env
  fi
  if grep -q '^PG_DB=' .env; then
    sed -i.bak "s/^PG_DB=.*/PG_DB=${PG_DB}/" .env
  else
    echo "PG_DB=${PG_DB}" >> .env
  fi
  if grep -q '^PG_USER=' .env; then
    sed -i.bak "s/^PG_USER=.*/PG_USER=${PG_USER}/" .env
  else
    echo "PG_USER=${PG_USER}" >> .env
  fi
  if grep -q '^PG_PASSWORD=' .env; then
    sed -i.bak "s/^PG_PASSWORD=.*/PG_PASSWORD=${PG_PASSWORD}/" .env
  else
    echo "PG_PASSWORD=${PG_PASSWORD}" >> .env
  fi

  echo "---- After update ----"
  cat .env
  cd ..
}

# Update all required services
update_env "kafka-consumer"
update_env "websocket-manager"
update_env "websocket-server"

# Ask AWS account id (env or prompt)
if [ -z "${USER_AWS_ACCOUNT_ID:-}" ]; then 
  if [ -t 0 ]; then
    read -p "Enter AWS_ACCOUNT_ID: " USER_AWS_ACCOUNT_ID
  else
    USER_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-445567083195}"
  fi
fi
AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-$USER_AWS_ACCOUNT_ID}"

# Update push_to_ecr.sh with the correct AWS_ACCOUNT_ID
echo "Updating push_to_ecr.sh with AWS_ACCOUNT_ID: $AWS_ACCOUNT_ID"
sed -i.bak "s|AWS_ACCOUNT_ID=\"\${AWS_ACCOUNT_ID:-$AWS_ACCOUNT_ID}\"|AWS_ACCOUNT_ID=\"\${AWS_ACCOUNT_ID:-$AWS_ACCOUNT_ID}\"|" push_to_ecr.sh

# If parent script provided AWS_ACCOUNT_ID, restore it (dont let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

# Export AWS_ACCOUNT_ID for the push script
export AWS_ACCOUNT_ID

# Run push script
chmod +x push_to_ecr.sh
./push_to_ecr.sh
