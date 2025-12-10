#!/bin/bash

# Deploy to ECR Script for Tusta Order Execution Service
# This script builds and pushes a Docker image to AWS ECR and exits
# test
set -euo pipefail

# Configuration
REPO_URL="https://github.com/${GITHUB_ORG}/Tusta-Order-Placement-Lambda.git"
# GITHUB_TOKEN will be loaded from .env file
TOKENIZED_REPO_URL="https://${GITHUB_TOKEN}@github.com/${GITHUB_ORG}/Tusta-Order-Placement-Lambda.git"
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.ap-south-1.amazonaws.com"
ECR_REPOSITORY="client-order-execution"
AWS_REGION="ap-south-1"
REPO_DIR="Tusta-Order-Placement-Lambda"
CONFIG_FILE="$HOME/.deploy/client-order-execution.env"
# Branch to use (can override at runtime: GIT_BRANCH=my-branch ~/deploy_to_ecr.sh)
GIT_BRANCH="${GIT_BRANCH:-dev}"

# Ensure ECR repository name is lowercase and derive default Lambda name
ECR_REPOSITORY="$(echo "$ECR_REPOSITORY" | tr '[:upper:]' '[:lower:]')"
LAMBDA_FUNCTION_NAME="${LAMBDA_FUNCTION_NAME:-$ECR_REPOSITORY}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if required tools are installed
check_requirements() {
    log_info "Checking required tools..."
    
    local missing_tools=()
    
    if ! command -v aws &> /dev/null; then
        missing_tools+=("aws")
    fi
    
    if ! command -v docker &> /dev/null; then
        missing_tools+=("docker")
    fi
    
    if ! command -v git &> /dev/null; then
        missing_tools+=("git")
    fi
    
    if [ ${#missing_tools[@]} -ne 0 ]; then
        log_error "Missing required tools: ${missing_tools[*]}"
        log_error "Please install the missing tools and try again."
        exit 1
    fi
    
    log_success "All required tools are available"
}

# Print environment variables for debugging
print_environment_variables() {
    log_info "=== ENVIRONMENT VARIABLES DEBUG ==="
    log_info "DATABASE_URL: ${DATABASE_URL:-NOT_SET}"
    log_info "PROD_AWS_ACCESS_KEY: ${PROD_AWS_ACCESS_KEY:-NOT_SET}"
    log_info "PROD_AWS_SECRET_KEY: ${PROD_AWS_SECRET_KEY:-NOT_SET}"
    log_info "REDIS_HOST: ${REDIS_HOST:-NOT_SET}"
    log_info "REDIS_HOST_URL: ${REDIS_HOST_URL:-NOT_SET}"
    log_info "REDIS_PASSWORD: ${REDIS_PASSWORD:-NOT_SET}"
    log_info "REDIS_PORT: ${REDIS_PORT:-NOT_SET}"
    log_info "LOG_LEVEL: ${LOG_LEVEL:-NOT_SET}"
    log_info "TZ: ${TZ:-NOT_SET}"
    log_info "DEV_AWS_ACCESS_KEY_ID: ${DEV_AWS_ACCESS_KEY_ID:-NOT_SET}"
    log_info "DEV_AWS_SECRET_ACCESS_KEY: ${DEV_AWS_SECRET_ACCESS_KEY:-NOT_SET}"
    log_info "BROKER: ${BROKER:-NOT_SET}"
    log_info "SQS_URL: ${SQS_URL:-NOT_SET}"
    log_info "INSTRUMENTS_BUCKET: ${INSTRUMENTS_BUCKET:-NOT_SET}"
    log_info "OBJECT_NAME: ${OBJECT_NAME:-NOT_SET}"
    log_info "BUCKET_NAME: ${BUCKET_NAME:-NOT_SET}"
    log_info "GITHUB_TOKEN: ${GITHUB_TOKEN:-NOT_SET}"
    log_info "GITHUB_ORG: ${GITHUB_ORG:-NOT_SET}"
    log_info "AWS_ACCOUNT_ID: ${AWS_ACCOUNT_ID:-NOT_SET}"
    log_info "ECR_AWS_ACCESS_KEY_ID: ${ECR_AWS_ACCESS_KEY_ID:-NOT_SET}"
    log_info "ECR_AWS_SECRET_ACCESS_KEY: ${ECR_AWS_SECRET_ACCESS_KEY:-NOT_SET}"
    log_info "LAMBDA_FUNCTION_NAME: ${LAMBDA_FUNCTION_NAME:-NOT_SET}"
    log_info "GIT_BRANCH: ${GIT_BRANCH:-NOT_SET}"
    log_info "=== END ENVIRONMENT VARIABLES DEBUG ==="
}
# test
# Load environment configuration from a shared .env file
setup_environment() {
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
    REDIS_PORT=${REDIS_PORT:-6379}
    LOG_LEVEL=${LOG_LEVEL:-info}
    TZ=${TZ:-Asia/Kolkata}
    # Prefer REDIS_HOST_URL if provided (as per .env), fallback to REDIS_HOST
    if [ -n "${REDIS_HOST_URL:-}" ]; then
        REDIS_HOST="${REDIS_HOST_URL}"
    fi
    export DATABASE_URL
    export PROD_AWS_ACCESS_KEY
    export PROD_AWS_SECRET_KEY
    export REDIS_HOST
    export REDIS_PASSWORD
    export REDIS_PORT
    export LOG_LEVEL
    export TZ
    export DEV_AWS_ACCESS_KEY_ID
    export DEV_AWS_SECRET_ACCESS_KEY
    export BROKER
    export SQS_URL
    export INSTRUMENTS_BUCKET
    export OBJECT_NAME
    export BUCKET_NAME
    export BASE_URL
    
    # Print environment variables for debugging
    print_environment_variables
}

# Setup AWS credentials for deployment account
setup_aws_credentials() {
    log_info "Setting up AWS credentials for deployment account..."
    
    # Configure AWS credentials for the deployment account
    export AWS_ACCESS_KEY_ID="$ECR_AWS_ACCESS_KEY_ID"
    export AWS_SECRET_ACCESS_KEY="$ECR_AWS_SECRET_ACCESS_KEY"
    export AWS_DEFAULT_REGION="$AWS_REGION"
    
    log_success "AWS credentials configured for deployment account"
}

# Setup Git authentication
setup_git_auth() {
    log_info "Setting up Git authentication..."
    
    # Disable Git terminal prompts
    export GIT_TERMINAL_PROMPT=0
    
    # Clear any existing credential helpers to prevent conflicts
    git config --global --unset credential.helper 2>/dev/null || true
    git config --global --unset credential.https://github.com.helper 2>/dev/null || true
    
    log_success "Git authentication configured"
}

# Clone or update repository
manage_repository() {
    log_info "Managing repository..."
    log_info "Using git branch: $GIT_BRANCH"
    
    # Check if we're already in the repository directory
    if [ -f "Dockerfile" ] && [ -d ".git" ]; then
        log_info "Already in repository directory. Pulling latest changes..."
        
        # Use tokenized URL for pull operations
        git remote set-url origin "$TOKENIZED_REPO_URL"
        
        # Ensure repo is safe for git and expand refspec to all branches
        git config --global --add safe.directory "$(pwd)" 2>/dev/null || true
        git config --local remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*" 2>/dev/null || true

        # Fetch all branches and unshallow if necessary
        git fetch --prune --unshallow 2>/dev/null || true
        git fetch --all --prune || true
        (git switch "$GIT_BRANCH" 2>/dev/null || git checkout -B "$GIT_BRANCH" "origin/$GIT_BRANCH")
        git pull origin "$GIT_BRANCH" || true
        
        log_success "Repository updated"
        # Set global variable to current directory
        REPO_WORKING_DIR="$(pwd)"
    elif [ -d "$REPO_DIR" ]; then
        log_info "Repository exists. Pulling latest changes..."
        cd "$REPO_DIR"
        
        # Use tokenized URL for pull operations
        git remote set-url origin "$TOKENIZED_REPO_URL"
        
        # Ensure repo is safe for git and expand refspec to all branches
        git config --global --add safe.directory "$(pwd)" 2>/dev/null || true
        git config --local remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*" 2>/dev/null || true

        # Fetch all branches and unshallow if necessary
        git fetch --prune --unshallow 2>/dev/null || true
        git fetch --all --prune || true
        (git switch "$GIT_BRANCH" 2>/dev/null || git checkout -B "$GIT_BRANCH" "origin/$GIT_BRANCH")
        git pull origin "$GIT_BRANCH" || true
        
        log_success "Repository updated"
        # Set global variable to repository directory
        REPO_WORKING_DIR="$(pwd)"
    else
        log_info "Cloning repository..."
        git clone --branch "$GIT_BRANCH" --single-branch "$TOKENIZED_REPO_URL" "$REPO_DIR" || {
            log_warning "Branch '$GIT_BRANCH' not found remotely. Falling back to default clone..."
            git clone "$TOKENIZED_REPO_URL" "$REPO_DIR"
        }
        cd "$REPO_DIR"
        # Ensure we are on the requested branch if it exists
        (git switch "$GIT_BRANCH" 2>/dev/null || true)
        
        log_success "Repository cloned"
        # Set global variable to repository directory
        REPO_WORKING_DIR="$(pwd)"
    fi
}

# Create .env file in repository
create_env_file() {
    log_info "Creating .env file in repository..."
    
    # Change to repository directory
    cd "$REPO_WORKING_DIR"
    
    cat > .env << EOF
DATABASE_URL="$DATABASE_URL"
AWS_ACCESS_KEY="$PROD_AWS_ACCESS_KEY"
AWS_SECRET_KEY="$PROD_AWS_SECRET_KEY"
REDIS_HOST_URL="$REDIS_HOST"
REDIS_PORT="$REDIS_PORT"
LOG_LEVEL="$LOG_LEVEL"
TZ="$TZ"
DEV_AWS_ACCESS_KEY_ID="$DEV_AWS_ACCESS_KEY_ID"
DEV_AWS_SECRET_ACCESS_KEY="$DEV_AWS_SECRET_ACCESS_KEY"
BROKER="$BROKER"
SQS_URL="$SQS_URL"
INSTRUMENTS_BUCKET="$INSTRUMENTS_BUCKET"
OBJECT_NAME="$OBJECT_NAME"
BUCKET_NAME="$BUCKET_NAME"
BASE_URL="$BASE_URL"
EOF
    
    log_success ".env file created"
}

# Setup AWS ECR
setup_ecr() {
    log_info "Setting up AWS ECR..."
    
    # Login to ECR
    log_info "Logging in to ECR..."
    aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$ECR_REGISTRY"
    
    # Create repository if it doesn't exist
    log_info "Ensuring ECR repository exists..."
    aws ecr describe-repositories --repository-names "$ECR_REPOSITORY" --region "$AWS_REGION" 2>/dev/null || {
        log_info "Creating ECR repository..."
        aws ecr create-repository --repository-name "$ECR_REPOSITORY" --region "$AWS_REGION"
        log_success "ECR repository created"
    }
    
    log_success "ECR setup completed"
}
#test2
#test
# Build and push Docker image
build_and_push_image() {
    log_info "Building Docker image for ARM64..."
    
    # Change to repository directory
    cd "$REPO_WORKING_DIR"
    
    # Sanity check
    if [ ! -f "Dockerfile" ]; then
        log_error "Dockerfile not found at $REPO_WORKING_DIR. Current dir: $(pwd)"
        ls -la || true
        exit 1
    fi
    
    local image_uri="$ECR_REGISTRY/$ECR_REPOSITORY:latest"
    
    # Optional SSH key for private repo access (only if present)
    USE_SSH_SECRET="false"
    if [ -f "id_rsa" ] || [ -f "id_ed25519" ]; then
      log_info "SSH key found; enabling build secret for private repo access"
      [ -f "id_ed25519" ] && cp id_ed25519 id_rsa 2>/dev/null || true
      USE_SSH_SECRET="true"
    else
      log_warning "SSH key not found; proceeding without build secret"
    fi
    
    # Build Docker image with ARM64 architecture
    if [ "$USE_SSH_SECRET" = "true" ]; then
      docker buildx build \
        --platform linux/arm64 \
        --load \
        --secret id=ssh_private_key,src=id_rsa \
        --build-arg GITHUB_TOKEN="$GITHUB_TOKEN" \
        --build-arg DATABASE_URL="$DATABASE_URL" \
        --build-arg AWS_ACCESS_KEY="$PROD_AWS_ACCESS_KEY" \
        --build-arg AWS_SECRET_KEY="$PROD_AWS_SECRET_KEY" \
        --build-arg REDIS_HOST_URL="$REDIS_HOST" \
        --build-arg REDIS_PORT="$REDIS_PORT" \
        --build-arg LOG_LEVEL="$LOG_LEVEL" \
        --build-arg TZ="$TZ" \
        --build-arg BASE_URL="$BASE_URL" \
        --provenance=false \
        --sbom=false \
        -t "$image_uri" \
        .
    else
      docker buildx build \
        --platform linux/arm64 \
        --load \
        --build-arg GITHUB_TOKEN="$GITHUB_TOKEN" \
        --build-arg DATABASE_URL="$DATABASE_URL" \
        --build-arg AWS_ACCESS_KEY="$PROD_AWS_ACCESS_KEY" \
        --build-arg AWS_SECRET_KEY="$PROD_AWS_SECRET_KEY" \
        --build-arg REDIS_HOST_URL="$REDIS_HOST" \
        --build-arg REDIS_PORT="$REDIS_PORT" \
        --build-arg LOG_LEVEL="$LOG_LEVEL" \
        --build-arg TZ="$TZ" \
        --build-arg BASE_URL="$BASE_URL" \
        --provenance=false \
        --sbom=false \
        -t "$image_uri" \
        .
    fi
    
    log_success "Docker image built successfully"
    
    # Push image to ECR
    log_info "Pushing image to ECR..."
    docker push "$image_uri"
    
    log_success "Image pushed to ECR: $image_uri"
}

# Update existing Lambda function code to latest image and apply env vars
update_lambda_with_image_and_env() {
    local image_uri="$ECR_REGISTRY/$ECR_REPOSITORY:latest"
    local fn_name="$LAMBDA_FUNCTION_NAME"

    log_info "Updating Lambda function code for '$fn_name' to image: $image_uri"
    aws lambda update-function-code \
        --function-name "$fn_name" \
        --image-uri "$image_uri" \
        --region "$AWS_REGION" >/dev/null

    log_info "Waiting for Lambda code update to complete..."
    aws lambda wait function-updated \
        --function-name "$fn_name" \
        --region "$AWS_REGION"

    # Build env var pairs ONLY from variables managed by this script
    # Map entered PROD_* to runtime AWS_* expected by the app
    local env_pairs=""
    [ -n "${DATABASE_URL:-}" ] && env_pairs+="DATABASE_URL=${DATABASE_URL}"
    [ -n "${PROD_AWS_ACCESS_KEY:-}" ] && env_pairs+="${env_pairs:+,}PROD_AWS_ACCESS_KEY=${PROD_AWS_ACCESS_KEY}"
    [ -n "${PROD_AWS_SECRET_KEY:-}" ] && env_pairs+="${env_pairs:+,}PROD_AWS_SECRET_KEY=${PROD_AWS_SECRET_KEY}"
    [ -n "${REDIS_HOST:-}" ] && env_pairs+="${env_pairs:+,}REDIS_HOST_URL=${REDIS_HOST}"
    [ -n "${REDIS_HOST:-}" ] && env_pairs+="${env_pairs:+,}REDIS_HOST=${REDIS_HOST}"
    [ -n "${REDIS_PORT:-}" ] && env_pairs+="${env_pairs:+,}REDIS_PORT=${REDIS_PORT}"
    [ -n "${REDIS_PASSWORD:-}" ] && env_pairs+="${env_pairs:+,}REDIS_PASSWORD=${REDIS_PASSWORD}"
    [ -n "${LOG_LEVEL:-}" ] && env_pairs+="${env_pairs:+,}LOG_LEVEL=${LOG_LEVEL}"
    [ -n "${TZ:-}" ] && env_pairs+="${env_pairs:+,}TZ=${TZ}"
    [ -n "${DEV_AWS_ACCESS_KEY_ID:-}" ] && env_pairs+="${env_pairs:+,}DEV_AWS_ACCESS_KEY_ID=${DEV_AWS_ACCESS_KEY_ID}"
    [ -n "${DEV_AWS_SECRET_ACCESS_KEY:-}" ] && env_pairs+="${env_pairs:+,}DEV_AWS_SECRET_ACCESS_KEY=${DEV_AWS_SECRET_ACCESS_KEY}"
    [ -n "${BROKER:-}" ] && env_pairs+="${env_pairs:+,}BROKER=${BROKER}"
    [ -n "${SQS_URL:-}" ] && env_pairs+="${env_pairs:+,}SQS_URL=${SQS_URL}"
    [ -n "${INSTRUMENTS_BUCKET:-}" ] && env_pairs+="${env_pairs:+,}INSTRUMENTS_BUCKET=${INSTRUMENTS_BUCKET}"
    [ -n "${OBJECT_NAME:-}" ] && env_pairs+="${env_pairs:+,}OBJECT_NAME=${OBJECT_NAME}"
    [ -n "${BUCKET_NAME:-}" ] && env_pairs+="${env_pairs:+,}BUCKET_NAME=${BUCKET_NAME}"
    [ -n "${BASE_URL:-}" ] && env_pairs+="${env_pairs:+,}BASE_URL=${BASE_URL}"

    if [ -n "$env_pairs" ]; then
        log_info "Updating Lambda environment variables..."
        local attempt
        for attempt in 1 2 3 4 5; do
            if aws lambda update-function-configuration \
                --function-name "$fn_name" \
                --environment "Variables={$env_pairs}" \
                --region "$AWS_REGION" >/dev/null; then
                break
            fi
            log_warning "Resource conflict while updating env vars. Retrying in 5s (attempt ${attempt}/5)..."
            sleep 5
        done

        log_info "Waiting for Lambda configuration update to complete..."
        aws lambda wait function-updated \
            --function-name "$fn_name" \
            --region "$AWS_REGION"
    else
        log_info "No environment variables to update on Lambda. Skipping env update."
    fi

    log_success "Lambda updated: $fn_name"
}

# Configure Lambda resources (timeout and memory)
configure_lambda_resources() {
    local fn_name="$LAMBDA_FUNCTION_NAME"
    log_info "Configuring Lambda resources (timeout 30s, memory 2048 MB) for '$fn_name'..."

    if aws lambda update-function-configuration \
        --function-name "$fn_name" \
        --timeout 30 \
        --memory-size 2048 \
        --region "$AWS_REGION" >/dev/null; then
        log_info "Waiting for Lambda configuration update to complete..."
        aws lambda wait function-updated \
            --function-name "$fn_name" \
            --region "$AWS_REGION"
        log_success "Lambda resources configured for '$fn_name'"
    else
        log_warning "Failed to update Lambda resources for '$fn_name'. Continuing without change."
    fi
}

# Test Lambda invocation with a provided payload
test_lambda() {
    local payload_file="lambda-test-payload.json"
    local response_file="lambda-test-response.json"
    local fn_name="$LAMBDA_FUNCTION_NAME"

    # Ensure old files are removed
    rm -f "./$payload_file" "./$response_file" 2>/dev/null || true

    log_info "Writing test payload to ./$payload_file"
    cat > "./$payload_file" << 'EOF'
{
  "Records": [
    {
      "messageId": "test-1",
      "body": "{\"alert_id\":\"e4371663-2f14-48af-87f9-d6f091d041f1\",\"trade_type\":\"BUY\",\"position_size\":\"1\",\"leg_id\":null,\"status\":null,\"message\":\"ENTRY Triggered\"}"
    }
  ]
}
EOF

    # Validate JSON if python3 is available
    if command -v python3 >/dev/null 2>&1; then
        if ! python3 -m json.tool < "./$payload_file" >/dev/null 2>&1; then
            log_error "Test payload JSON is invalid. Aborting Lambda test."
            rm -f "./$payload_file" "./$response_file" 2>/dev/null || true
            return
        fi
    fi

    log_info "Invoking Lambda '$fn_name' for test..."
    local invoke_stdout
    if ! invoke_stdout="$(aws lambda invoke \
        --function-name "$fn_name" \
        --region "$AWS_REGION" \
        --cli-binary-format raw-in-base64-out \
        --payload fileb://"$payload_file" \
        "$response_file" 2> ./lambda-invoke-stderr.txt)"; then
        log_error "Lambda invoke command failed. Stderr: $(cat ./lambda-invoke-stderr.txt 2>/dev/null || true)"
        rm -f "./$payload_file" "./$response_file" ./lambda-invoke-stderr.txt 2>/dev/null || true
        return
    fi

    # Assess response
    if [ -s "./$response_file" ]; then
        local response_content
        response_content="$(cat "./$response_file")"
        if echo "$response_content" | grep -q "errorMessage"; then
            log_error "Lambda test failed. Response contains errorMessage. Response: $response_content"
        else
            log_success "Lambda test succeeded. Response: $response_content"
        fi
    else
        log_error "Lambda test failed. Response file is empty or missing."
    fi

    # Cleanup temporary files
    rm -f "./$payload_file" "./$response_file" ./lambda-invoke-stderr.txt 2>/dev/null || true
}
# Cleanup function
cleanup() {
    log_info "Cleaning up temporary files..."
    
    # Remove SSH key file if it was created
    if [ -f "id_rsa" ] && [ -f "id_ed25519" ]; then
        rm -f id_rsa
    fi
    
    # Sanitize remote URL
    if [ -n "${REPO_WORKING_DIR:-}" ] && [ -d "$REPO_WORKING_DIR" ]; then
        cd "$REPO_WORKING_DIR"
        git remote set-url origin "$REPO_URL" 2>/dev/null || true
    fi
    
    log_success "Cleanup completed"
}

# Main execution
main() {
    log_info "Starting deployment to ECR..."
    
    # Set up cleanup trap
    trap cleanup EXIT
    
    # Check requirements
    check_requirements
    
    # Setup environment
    setup_environment
    
    # Setup AWS credentials
    setup_aws_credentials
    
    # Setup Git authentication
    setup_git_auth
    
    # Manage repository
    manage_repository
    
    # Create .env file
    create_env_file
    
    # Setup ECR
    setup_ecr
    
    # Build and push image
    build_and_push_image

    # Update Lambda (code + env) without creating roles or prompting
    update_lambda_with_image_and_env

    # Configure Lambda resources and test invocation
    configure_lambda_resources
    test_lambda

    log_success "Deployment completed successfully!"
    log_info "Image URI: $ECR_REGISTRY/$ECR_REPOSITORY:latest"
}

# Run main function
main "$@"