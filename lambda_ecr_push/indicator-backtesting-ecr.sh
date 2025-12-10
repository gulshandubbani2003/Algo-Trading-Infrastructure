#!/bin/bash
# Deploy to ECR for Tusta-Indicator-Based-Backtesting-New
# - Builds ARM64 Docker image, pushes to ECR, updates Lambda image

set -euo pipefail

# Load .env early if running standalone (before using variables)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "$SCRIPT_DIR/.env" ]; then
    set -o allexport
    eval "$(sed 's/\r$//' "$SCRIPT_DIR/.env")"
    set +o allexport
fi

# -------------------------
# Config (static constants)
# -------------------------
REPO_NAME="Tusta-Indicator-Based-Backtesting-New"
REPO_URL="https://github.com/${GITHUB_ORG}/${REPO_NAME}.git"
# GITHUB_TOKEN will be loaded from .env file
TOKENIZED_REPO_URL="https://${GITHUB_TOKEN}@github.com/${GITHUB_ORG}/${REPO_NAME}.git"

AWS_REGION="ap-south-1"
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
ECR_REPOSITORY="client-backtesting-lambda"

REPO_DIR="${REPO_NAME}"
CONFIG_FILE="$HOME/.deploy/${REPO_NAME}.env"
# Branch selection (default: dev). Override with: GIT_BRANCH=client ~/deploy_to_ecr.sh
GIT_BRANCH="${GIT_BRANCH:-dev}"
# Ensure ECR repository name is lowercase (AWS requirement)
ECR_REPOSITORY="$(echo "$ECR_REPOSITORY" | tr '[:upper:]' '[:lower:]')"
# Default Lambda function name = ECR repo name (can override by exporting LAMBDA_FUNCTION_NAME)
LAMBDA_FUNCTION_NAME="${LAMBDA_FUNCTION_NAME:-client-backtesting-lambda}"
# SQS Queue name for this Lambda (used for version-based SQS mapping)
SQS_QUEUE_NAME="${SQS_QUEUE_NAME:-client-backtest-queue}"

# -------------------------
# Output colors
# -------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info(){ echo -e "${BLUE}[INFO]${NC} $1"; }
log_success(){ echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn(){ echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error(){ echo -e "${RED}[ERROR]${NC} $1"; }

# -------------------------
# Requirements
# -------------------------
check_requirements(){
  log_info "Checking required tools..."
  local missing=()
  command -v aws >/dev/null 2>&1 || missing+=("aws")
  command -v docker >/dev/null 2>&1 || missing+=("docker")
  command -v git >/dev/null 2>&1 || missing+=("git")
  if [ ${#missing[@]} -gt 0 ]; then
    log_error "Missing: ${missing[*]}. Install and retry."
    exit 1
  fi
  log_success "All required tools present."
}

# -------------------------
# Environment setup
# -------------------------
setup_environment(){
  log_info "Setting up environment configuration..."
  local SCRIPT_DIR
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  if [ -f "$SCRIPT_DIR/.env" ]; then
    log_info "Loading configuration from $SCRIPT_DIR/.env"
    set -o allexport
    # shellcheck disable=SC1091
        eval "$(sed 's/\r$//' "$SCRIPT_DIR/.env")"
    set +o allexport
  else
    log_error "Missing $SCRIPT_DIR/.env. Please create it first."
    exit 1
  fi
  # Defaults
  S3_ENABLED=${S3_ENABLED:-true}
  REDIS_PORT=${REDIS_PORT:-6379}
  LOG_LEVEL=${LOG_LEVEL:-INFO}
  export S3_ENABLED REDIS_HOST REDIS_PORT REDIS_PASSWORD LOG_LEVEL
  export S3_BUCKET_NAME S3_PROD_ACCESS_KEY_ID S3_PROD_SECRET_ACCESS_KEY
  export API_URL API_TOKEN
  export BASE_URL
}

# -------------------------
# Git auth
# -------------------------
setup_git_auth(){
  log_info "Configuring Git to use token and avoid prompts..."
  export GIT_TERMINAL_PROMPT=0
  git config --global --unset credential.helper 2>/dev/null || true
  git config --global --unset "credential.https://github.com.helper" 2>/dev/null || true
  log_success "Git auth configured."
}

# -------------------------
# Repo management
# -------------------------
REPO_WORKING_DIR=""
manage_repository(){
  log_info "Preparing repository. Branch: $GIT_BRANCH"

  if [ -f "Dockerfile" ] && [ -d ".git" ]; then
    log_info "In a Git repo already: $(pwd)"
    
    # Fix ownership if running as root
    if [ "$(id -u)" -eq 0 ]; then
      chown -R root:root . 2>/dev/null || true
    fi
    
    git remote set-url origin "$TOKENIZED_REPO_URL"
    git config --global --add safe.directory "$(pwd)" 2>/dev/null || true
    git config --local remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*" 2>/dev/null || true
    git fetch --prune --unshallow 2>/dev/null || true
    git fetch --all --prune || true
    (git switch "$GIT_BRANCH" 2>/dev/null || git checkout -B "$GIT_BRANCH" "origin/$GIT_BRANCH" 2>/dev/null || true)
    # Discard local .env changes before pull (we'll overwrite it anyway)
    git checkout -- .env 2>/dev/null || git restore .env 2>/dev/null || true
    git config pull.rebase false
    git pull origin "$GIT_BRANCH" || true
    REPO_WORKING_DIR="$(pwd)"
  elif [ -d "$REPO_DIR" ]; then
    # Fix ownership if running as root
    if [ "$(id -u)" -eq 0 ]; then
      chown -R root:root "$REPO_DIR" 2>/dev/null || true
    fi
    
    cd "$REPO_DIR"
    git remote set-url origin "$TOKENIZED_REPO_URL"
    git config --global --add safe.directory "$(pwd)" 2>/dev/null || true
    git config --local remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*" 2>/dev/null || true
    git fetch --prune --unshallow 2>/dev/null || true
    git fetch --all --prune || true
    (git switch "$GIT_BRANCH" 2>/dev/null || git checkout -B "$GIT_BRANCH" "origin/$GIT_BRANCH" 2>/dev/null || true)
    # Discard local .env changes before pull (we'll overwrite it anyway)
    git checkout -- .env 2>/dev/null || git restore .env 2>/dev/null || true
    git config pull.rebase false
    git pull origin "$GIT_BRANCH" || true
    REPO_WORKING_DIR="$(pwd)"
  else
    log_info "Cloning repository..."
    if ! git clone --branch "$GIT_BRANCH" --single-branch "$TOKENIZED_REPO_URL" "$REPO_DIR"; then
      log_warn "Branch '$GIT_BRANCH' not found. Cloning default branch..."
      git clone "$TOKENIZED_REPO_URL" "$REPO_DIR"
    fi
    cd "$REPO_DIR"
    (git switch "$GIT_BRANCH" 2>/dev/null || true)
    REPO_WORKING_DIR="$(pwd)"
  fi

  # Sanitize remote URL after operations (remove token)
  git remote set-url origin "$REPO_URL" || true
  log_success "Repository ready at $REPO_WORKING_DIR"
}

# -------------------------
# Create .env in repo
# -------------------------
create_env_file(){
  log_info "Writing .env into repo..."
  cd "$REPO_WORKING_DIR"
  cat > .env <<EOF
S3_ENABLED="true"
REDIS_HOST="${REDIS_HOST:-}"
REDIS_PORT="${REDIS_PORT:-}"
REDIS_PASSWORD="${REDIS_PASSWORD:-}"
LOG_LEVEL="${LOG_LEVEL:-}"

S3_BUCKET_NAME="${S3_BUCKET_NAME:-}"
S3_PROD_ACCESS_KEY_ID="${S3_PROD_ACCESS_KEY_ID:-}"
S3_PROD_SECRET_ACCESS_KEY="${S3_PROD_SECRET_ACCESS_KEY:-}"

API_URL="${API_URL:-}"
API_TOKEN="${API_TOKEN:-}"
BASE_URL="${BASE_URL:-}"
EOF
  log_success ".env created."
}

# -------------------------
# ECR setup
# -------------------------
setup_ecr(){
  log_info "Logging in to ECR and ensuring repo exists..."
  aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$ECR_REGISTRY"
  aws ecr describe-repositories --repository-names "$ECR_REPOSITORY" --region "$AWS_REGION" >/dev/null 2>&1 || {
    aws ecr create-repository --repository-name "$ECR_REPOSITORY" --region "$AWS_REGION" >/dev/null
    log_info "Created ECR repo: $ECR_REPOSITORY"
  }
  log_success "ECR ready."
}

# -------------------------
# Build and push image
# -------------------------
build_and_push_image(){
  log_info "Building ARM64 Docker image..."
  cd "$REPO_WORKING_DIR"

  if [ ! -f "Dockerfile" ]; then
    log_error "Dockerfile not found in $REPO_WORKING_DIR"
    exit 1
  fi

  local image_uri="$ECR_REGISTRY/$ECR_REPOSITORY:latest"

  # Prepare build-args from config file keys
  declare -a BUILD_ARGS_KEYS=(
    S3_ENABLED REDIS_HOST REDIS_PORT REDIS_PASSWORD LOG_LEVEL
    S3_BUCKET_NAME S3_PROD_ACCESS_KEY_ID S3_PROD_SECRET_ACCESS_KEY
    API_URL API_TOKEN BASE_URL
  )

  local build_args=()
  for k in "${BUILD_ARGS_KEYS[@]}"; do
    val="${!k-}"
    build_args+=(--build-arg "$k=$val")
  done

  docker buildx build \
    --platform linux/arm64 \
    --load \
    --provenance=false \
    --sbom=false \
    "${build_args[@]}" \
    -t "$image_uri" \
    .

  log_success "Image built: $image_uri"

  log_info "Pushing image to ECR..."
  docker push "$image_uri"
  log_success "Pushed: $image_uri"

  # Resolve the digest for :latest with retries using batch-get-image and schema2 manifest
  local digest=""
  for attempt in 1 2 3 4 5 6 7 8 9 10; do
    set +e
    digest=$(aws ecr batch-get-image \
      --repository-name "$ECR_REPOSITORY" \
      --image-ids imageTag=latest \
      --accepted-media-types application/vnd.docker.distribution.manifest.v2+json \
      --region "$AWS_REGION" \
      --query 'images[0].imageId.imageDigest' \
      --output text 2>/dev/null)
    rc=$?
    set -e
    if [ $rc -eq 0 ] && [ -n "$digest" ] && [ "$digest" != "None" ]; then
      break
    fi
    log_warn "Waiting for ECR to publish image digest... (${attempt}/10)"
    sleep 5
  done

  if [ -z "$digest" ] || [ "$digest" = "None" ]; then
    log_warn "Could not resolve digest for :latest. Proceeding with tag URI."
    echo "$image_uri"
  else
    local image_uri_with_digest="$ECR_REGISTRY/$ECR_REPOSITORY@$digest"
    log_info "Resolved digest: $digest"
    echo "$image_uri_with_digest"
  fi
}

# Ensure Lambda function exists, create if not
ensure_lambda_exists() {
  local image_uri="$ECR_REGISTRY/$ECR_REPOSITORY:latest"
  local function_name="${LAMBDA_FUNCTION_NAME:-$ECR_REPOSITORY}"
  
  # Check if Lambda exists
  if aws lambda get-function --function-name "$function_name" --region "$AWS_REGION" >/dev/null 2>&1; then
    log_info "Lambda function '$function_name' already exists. Skipping creation."
    return 0
  fi
  
  # Lambda doesn't exist, create it
  log_info "Lambda function '$function_name' not found. Creating it..."
  
  # Get IAM role ARN (construct from known pattern)
  local role_name="${VPC_NAME:-tusta-vpc}-lambda-role"
  local role_arn="arn:aws:iam::${AWS_ACCOUNT_ID}:role/$role_name"
  
  # Verify role exists
  if ! aws iam get-role --role-name "$role_name" >/dev/null 2>&1; then
    log_error "IAM role '$role_name' not found. Cannot create Lambda."
    exit 1
  fi
  
  # Create Lambda function
  aws lambda create-function \
    --function-name "$function_name" \
    --role "$role_arn" \
    --package-type Image \
    --code "ImageUri=$image_uri" \
    --architectures arm64 \
    --timeout 300 \
    --memory-size 2048 \
    --region "$AWS_REGION" >/dev/null
  
  log_info "Waiting for Lambda creation to complete..."
  aws lambda wait function-active \
    --function-name "$function_name" \
    --region "$AWS_REGION"
  
  log_success "Lambda function '$function_name' created successfully."
}

#TEST
# -------------------------
# Update Lambda image and environment
# -------------------------
update_lambda(){
  local image_uri="$1"
  local function_name="${LAMBDA_FUNCTION_NAME:-$ECR_REPOSITORY}"
  
  # Step 1: Set environment variables FIRST (on $LATEST)
  log_info "Setting environment variables on Lambda '$function_name'..."
  # Prepare env variables from known keys only (those already managed by this script)
  declare -a KEYS=(
    S3_ENABLED REDIS_HOST REDIS_PORT REDIS_PASSWORD LOG_LEVEL
    S3_BUCKET_NAME S3_PROD_ACCESS_KEY_ID S3_PROD_SECRET_ACCESS_KEY
    API_URL API_TOKEN BASE_URL
  )

  local env_pairs=""
  for key in "${KEYS[@]}"; do
    val="${!key-}"
    if [ -n "$val" ]; then
      # Escape embedded quotes
      val_escaped="${val//\"/\\\"}"
      env_pairs+="${env_pairs:+,}${key}=${val_escaped}"
    fi
  done

  if [ -n "$env_pairs" ]; then
    local attempt
    for attempt in 1 2 3 4 5; do
      if aws lambda update-function-configuration \
        --function-name "$function_name" \
        --environment "Variables={$env_pairs}" \
        --region "$AWS_REGION" >/dev/null; then
        break
      fi
      log_warn "Env update conflict; retrying in 5s (${attempt}/5)..."
      sleep 5
    done

    log_info "Waiting for Lambda configuration update to complete..."
    aws lambda wait function-updated \
      --function-name "$function_name" \
      --region "$AWS_REGION"
    log_success "Environment variables updated"
  else
    log_info "No environment variables to update. Skipping."
  fi

  # Step 2: Update function code (without --publish)
  log_info "Updating Lambda '$function_name' code to image: $image_uri"
  aws lambda update-function-code \
    --function-name "$function_name" \
    --image-uri "$image_uri" \
    --region "$AWS_REGION" >/dev/null

  log_info "Waiting for Lambda code update to complete..."
  aws lambda wait function-updated \
    --function-name "$function_name" \
    --region "$AWS_REGION"

  log_success "Lambda code updated: $function_name"
}

# -------------------------
# Configure Lambda resources (timeout, memory)
# -------------------------
configure_lambda_resources(){
  local function_name="${LAMBDA_FUNCTION_NAME:-$ECR_REPOSITORY}"
  log_info "Configuring Lambda '$function_name' timeout=30s, memory=2048MB..."

  if aws lambda update-function-configuration \
    --function-name "$function_name" \
    --timeout 30 \
    --memory-size 2048 \
    --region "$AWS_REGION" >/dev/null 2>&1; then
    log_info "Waiting for Lambda configuration update to complete..."
    aws lambda wait function-updated \
      --function-name "$function_name" \
      --region "$AWS_REGION"
    log_success "Lambda resources configured."
  else
    log_warn "Failed to update Lambda resources. Continuing without halting."
  fi
}

# -------------------------
# Publish new Lambda version (captures current $LATEST state including env vars)
# -------------------------
publish_lambda_version(){
  local function_name="${LAMBDA_FUNCTION_NAME:-$ECR_REPOSITORY}"
  log_info "Publishing new Lambda version for '$function_name'..."
  
  local version_output
  version_output=$(aws lambda publish-version \
    --function-name "$function_name" \
    --description "Deployed at $(date -u +'%Y-%m-%d %H:%M:%S UTC')" \
    --region "$AWS_REGION" \
    --query 'Version' --output text 2>/dev/null)
  
  if [ -z "$version_output" ] || [ "$version_output" = "None" ]; then
    log_error "Failed to publish Lambda version"
    return 1
  fi
  
  export PUBLISHED_VERSION="$version_output"
  log_success "Published Lambda version: $PUBLISHED_VERSION"
  return 0
}

# -------------------------
# Update SQS event source mapping to use only the latest published version
# -------------------------
update_sqs_mapping(){
  if [ -z "${PUBLISHED_VERSION:-}" ]; then
    log_warn "No published version available. Skipping SQS mapping update."
    return 0
  fi

  local function_name="${LAMBDA_FUNCTION_NAME:-$ECR_REPOSITORY}"
  log_info "Updating SQS mapping to use version $PUBLISHED_VERSION..."
  
  # Get SQS queue URL and ARN
  local queue_url
  queue_url=$(aws sqs get-queue-url \
    --queue-name "$SQS_QUEUE_NAME" \
    --region "$AWS_REGION" \
    --query 'QueueUrl' --output text 2>/dev/null || echo "")
  
  if [ -z "$queue_url" ]; then
    log_warn "SQS queue '$SQS_QUEUE_NAME' not found. Skipping SQS mapping update."
    return 0
  fi
  
  local sqs_queue_arn
  sqs_queue_arn=$(aws sqs get-queue-attributes \
    --queue-url "$queue_url" \
    --attribute-names QueueArn \
    --region "$AWS_REGION" \
    --query 'Attributes.QueueArn' --output text 2>/dev/null)
  
  if [ -z "$sqs_queue_arn" ]; then
    log_warn "Failed to get SQS queue ARN. Skipping SQS mapping update."
    return 0
  fi
  
  # Delete all existing event source mappings for this SQS queue
  log_info "Removing old SQS event source mappings..."
  local uuids
  uuids=$(aws lambda list-event-source-mappings \
    --event-source-arn "$sqs_queue_arn" \
    --region "$AWS_REGION" \
    --query 'EventSourceMappings[].UUID' --output text 2>/dev/null)
  
  if [ -n "$uuids" ]; then
    for uuid in $uuids; do
      log_info "Deleting mapping: $uuid"
      aws lambda delete-event-source-mapping \
        --uuid "$uuid" \
        --region "$AWS_REGION" >/dev/null 2>&1 || true
    done
    sleep 5
  fi
  
  # Create new event source mapping pointing to the published version
  log_info "Creating new SQS mapping for version $PUBLISHED_VERSION..."
  if aws lambda create-event-source-mapping \
    --event-source-arn "$sqs_queue_arn" \
    --function-name "${function_name}:${PUBLISHED_VERSION}" \
    --batch-size 10 \
    --maximum-batching-window-in-seconds 5 \
    --region "$AWS_REGION" >/dev/null 2>&1; then
    log_success "SQS mapping updated to use version $PUBLISHED_VERSION"
  else
    log_warn "Failed to create new SQS mapping. Old version may still be active."
  fi
}

# -------------------------
# Test Lambda invocation
# -------------------------
test_lambda(){
  local function_name="${LAMBDA_FUNCTION_NAME:-$ECR_REPOSITORY}"
  local payload_file="./lambda-test-payload.json"
  local response_file="./lambda-test-response.json"
  local stdout_log="./lambda-test-stdout.log"
  local stderr_log="./lambda-test-stderr.log"

  # Ensure clean slate
  rm -f "$payload_file" "$response_file" "$stdout_log" "$stderr_log"

  log_info "Writing test payload to $payload_file"
  cat > "$payload_file" <<'EOF'
{
  "strategy": {
    "strategy_name": "Test Strategy",
    "instrument": "NIFTY",
    "year": 2024,
    "start_date": "2024-01-01",
    "end_date": "2024-12-10",
    "start_time": "2024-01-01T09:15:00+05:30",
    "end_time": "2024-01-01T15:30:00+05:30",
    "indicators": {
      "ema_20": {
        "type": "ema",
        "params": {
          "length": 20
        },
        "source": "close",
        "timeframe": "1m"
      }
    },
    "entry_conditions": {
      "operation": "and",
      "conditions": [
        {
          "operation": "above",
          "left": {
            "indicator": "ema_20",
            "candle_offset": 0
          },
          "right": {
            "constant": 100
          }
        }
      ]
    },
    "exit_conditions": {
      "operation": "or",
      "conditions": [
        {
          "operation": "below",
          "left": {
            "indicator": "ema_20",
            "candle_offset": 0
          },
          "right": {
            "constant": 90
          }
        }
      ]
    },
    "entry_legs": [
      {
        "expiry": "W",
        "lots": 1,
        "moneyness": 0,
        "order_direction": "BUY",
        "strike_direction": "CALL"
      }
    ],
    "exit_legs": [
      {
        "expiry": "W",
        "lots": 1,
        "moneyness": 0,
        "order_direction": "SELL",
        "strike_direction": "CALL"
      }
    ]
  }
}
EOF

  # Optional JSON validation
  if command -v python3 >/dev/null 2>&1; then
    if ! python3 - <<'PY'
import json,sys
json.load(open('lambda-test-payload.json','rb'))
print('OK')
PY
    then
      log_error "Payload JSON is invalid. Aborting test."
      rm -f "$payload_file" "$response_file"
      return 1
    fi
  fi

  log_info "Invoking Lambda '$function_name' with raw-binary payload..."
  if ! aws lambda invoke \
    --function-name "$function_name" \
    --payload fileb://lambda-test-payload.json \
    --cli-binary-format raw-in-base64-out \
    --region "$AWS_REGION" \
    "$response_file" 1>"$stdout_log" 2>"$stderr_log"; then
    log_error "Lambda invoke failed. See $stderr_log for details."
  fi

  if [ -s "$response_file" ]; then
    if grep -q 'errorMessage' "$response_file"; then
      log_error "Lambda returned an error. Response:"
      cat "$response_file"
    else
      log_success "Lambda invocation succeeded. Response:"
      cat "$response_file"
    fi
  else
    log_error "Lambda response file is empty or missing."
  fi

  # Cleanup required files
  rm -f "$payload_file" "$response_file"
}

# -------------------------
# Main
# -------------------------
main(){
  log_info "Starting deployment..."
  check_requirements
  setup_environment
  setup_git_auth
  manage_repository
  create_env_file
  setup_ecr
  image_uri="$(build_and_push_image | tail -n 1 | tr -d '[:space:]')"
  
  # Ensure Lambda exists (create if not)
  ensure_lambda_exists
  
  update_lambda "$image_uri"
  configure_lambda_resources
  
  # Publish new version (captures env vars + code)
  if publish_lambda_version; then
    # Update SQS mapping to use new version
    update_sqs_mapping
  else
    log_warn "Failed to publish version. SQS mapping not updated."
  fi
  
  test_lambda
  log_success "Done. Image: $image_uri"
  if [ -n "${PUBLISHED_VERSION:-}" ]; then
    log_info "Published version: $PUBLISHED_VERSION"
  fi
}

main "$@"