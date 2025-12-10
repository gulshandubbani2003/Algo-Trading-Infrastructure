#!/bin/bash

# Deploy to ECR Script for Tusta Prompt Lambda
# This script builds and pushes a Docker image to AWS ECR, then updates Lambda function

set -euo pipefail

# Load .env early if running standalone (before using variables)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "$SCRIPT_DIR/.env" ]; then
    set -o allexport
    eval "$(sed 's/\r$//' "$SCRIPT_DIR/.env")"
    set +o allexport
fi

# Configuration
REPO_URL="https://github.com/${GITHUB_ORG}/Tusta-Prompt-Lambda-Python.git"
# GITHUB_TOKEN will be loaded from .env file
TOKENIZED_REPO_URL="https://${GITHUB_TOKEN}@github.com/${GITHUB_ORG}/Tusta-Prompt-Lambda-Python.git"
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.ap-south-1.amazonaws.com"
ECR_REPOSITORY="client-prompt-lambda"
AWS_REGION="ap-south-1"
REPO_DIR="Tusta-Prompt-Lambda-Python"
CONFIG_FILE="$HOME/.deploy/client-prompt-lambda.env"
# Ensure ECR repository name is lowercase (AWS requirement)
ECR_REPOSITORY="$(echo "$ECR_REPOSITORY" | tr '[:upper:]' '[:lower:]')"
# Default Lambda function name = ECR repo name (can override by exporting LAMBDA_FUNCTION_NAME)
LAMBDA_FUNCTION_NAME="${LAMBDA_FUNCTION_NAME:-$ECR_REPOSITORY}"
# SQS Queue name for this Lambda (used for version-based SQS mapping)
SQS_QUEUE_NAME="${SQS_QUEUE_NAME:-client-prompt-queue}"
# Branch to use (can override at runtime: GIT_BRANCH=my-branch ~/deploy_to_ecr.sh)
GIT_BRANCH="${GIT_BRANCH:-dev}"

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
    PORT=${PORT:-3000}
    REDIS_DB=${REDIS_DB:-0}
    REDIS_PORT=${REDIS_PORT:-6379}
    export ANTHROPIC_API_KEY
    export FIREBASE_CREDENTIALS_PATH
    export GOOGLE_API_KEY
    export PORT
    export REDIS_DB
    export REDIS_HOST
    export REDIS_PASSWORD
    export REDIS_PORT
  export LINK
  export BASE_URL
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
        
        # Fix ownership if running as root
        if [ "$(id -u)" -eq 0 ]; then
            chown -R root:root . 2>/dev/null || true
        fi
        
        # Use tokenized URL for pull operations
        git remote set-url origin "$TOKENIZED_REPO_URL"
        
        # Ensure repo is safe for git (container/root runs) and expand refspec to all branches
        git config --global --add safe.directory "$(pwd)" 2>/dev/null || true
        git config --local remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*" 2>/dev/null || true

        # Fetch all branches and unshallow if necessary
        git fetch --prune --unshallow 2>/dev/null || true
        git fetch --all --prune || true
        (git switch "$GIT_BRANCH" 2>/dev/null || git checkout -B "$GIT_BRANCH" "origin/$GIT_BRANCH")
        # Discard local .env changes before pull (we'll overwrite it anyway)
        git checkout -- .env 2>/dev/null || git restore .env 2>/dev/null || true
        git pull origin "$GIT_BRANCH" || true
        
        log_success "Repository updated"
        # Set global variable to current directory
        REPO_WORKING_DIR="$(pwd)"
    elif [ -d "$REPO_DIR" ]; then
        log_info "Repository exists. Pulling latest changes..."
        
        # Fix ownership if running as root
        if [ "$(id -u)" -eq 0 ]; then
            chown -R root:root "$REPO_DIR" 2>/dev/null || true
        fi
        
        cd "$REPO_DIR"
        
        # Use tokenized URL for pull operations
        git remote set-url origin "$TOKENIZED_REPO_URL"
        
        # Ensure repo is safe for git (container/root runs) and expand refspec to all branches
        git config --global --add safe.directory "$(pwd)" 2>/dev/null || true
        git config --local remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*" 2>/dev/null || true

        # Fetch all branches and unshallow if necessary
        git fetch --prune --unshallow 2>/dev/null || true
        git fetch --all --prune || true
        (git switch "$GIT_BRANCH" 2>/dev/null || git checkout -B "$GIT_BRANCH" "origin/$GIT_BRANCH")
        # Discard local .env changes before pull (we'll overwrite it anyway)
        git checkout -- .env 2>/dev/null || git restore .env 2>/dev/null || true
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
ANTHROPIC_API_KEY="$ANTHROPIC_API_KEY"
FIREBASE_CREDENTIALS_PATH="$FIREBASE_CREDENTIALS_PATH"
GOOGLE_API_KEY="$GOOGLE_API_KEY"
PORT="$PORT"
REDIS_DB="$REDIS_DB"
REDIS_HOST="$REDIS_HOST"
REDIS_PASSWORD="$REDIS_PASSWORD"
REDIS_PORT="$REDIS_PORT"
LINK="${LINK:-}"
BASE_URL="$BASE_URL"
EOF
    
    log_success ".env file created"
}
# test
# Setup AWS ECR
setup_ecr() {
    log_info "Setting up AWS ECR..."
    
    # Login to ECR
    log_info "Logging in to ECR..."
    aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$ECR_REGISTRY"
    
    # Create repository if it doesn't exist
    log_info "Ensuring ECR repository exists..."
    aws ecr describe-repositories --repository-names "$ECR_REPOSITORY" --region "$AWS_REGION" >/dev/null 2>&1 || {
        log_info "Creating ECR repository..."
        aws ecr create-repository --repository-name "$ECR_REPOSITORY" --region "$AWS_REGION" >/dev/null 2>&1
        log_success "ECR repository created"
    }
    
    log_success "ECR setup completed"
}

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
    
    # Build Docker image with ARM64 architecture
    docker buildx build \
        --platform linux/arm64 \
        --load \
        --build-arg ANTHROPIC_API_KEY="$ANTHROPIC_API_KEY" \
        --build-arg FIREBASE_CREDENTIALS_PATH="$FIREBASE_CREDENTIALS_PATH" \
        --build-arg GOOGLE_API_KEY="$GOOGLE_API_KEY" \
        --build-arg PORT="$PORT" \
        --build-arg REDIS_DB="$REDIS_DB" \
        --build-arg REDIS_HOST="$REDIS_HOST" \
        --build-arg REDIS_PASSWORD="$REDIS_PASSWORD" \
        --build-arg REDIS_PORT="$REDIS_PORT" \
        --build-arg BASE_URL="$BASE_URL" \
        --provenance=false \
        --sbom=false \
        -t "$image_uri" \
        .
    
    log_success "Docker image built successfully"
    
    # Push image to ECR
    log_info "Pushing image to ECR..."
    docker push "$image_uri"
    
    log_success "Image pushed to ECR: $image_uri"
}

# Ensure Lambda function exists, create if not
ensure_lambda_exists() {
    local image_uri="$ECR_REGISTRY/$ECR_REPOSITORY:latest"
    
    # Check if Lambda exists
    if aws lambda get-function --function-name "$LAMBDA_FUNCTION_NAME" --region "$AWS_REGION" >/dev/null 2>&1; then
        log_info "Lambda function '$LAMBDA_FUNCTION_NAME' already exists. Skipping creation."
        return 0
    fi
    
    # Lambda doesn't exist, create it
    log_info "Lambda function '$LAMBDA_FUNCTION_NAME' not found. Creating it..."
    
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
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --role "$role_arn" \
        --package-type Image \
        --code "ImageUri=$image_uri" \
        --architectures arm64 \
        --timeout 300 \
        --memory-size 1024 \
        --region "$AWS_REGION" >/dev/null
    
    log_info "Waiting for Lambda creation to complete..."
    aws lambda wait function-active \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --region "$AWS_REGION"
    
    log_success "Lambda function '$LAMBDA_FUNCTION_NAME' created successfully."
}

# Update Lambda function code and environment variables
update_lambda() {
    local image_uri="$ECR_REGISTRY/$ECR_REPOSITORY:latest"
    
    # Step 1: Set environment variables FIRST (on $LATEST)
    log_info "Setting environment variables on Lambda function '$LAMBDA_FUNCTION_NAME'..."
    local env_pairs=""
    [ -n "${ANTHROPIC_API_KEY:-}" ] && env_pairs+="ANTHROPIC_API_KEY=${ANTHROPIC_API_KEY}"
    [ -n "${FIREBASE_CREDENTIALS_PATH:-}" ] && env_pairs+="${env_pairs:+,}FIREBASE_CREDENTIALS_PATH=${FIREBASE_CREDENTIALS_PATH}"
    [ -n "${GOOGLE_API_KEY:-}" ] && env_pairs+="${env_pairs:+,}GOOGLE_API_KEY=${GOOGLE_API_KEY}"
    [ -n "${PORT:-}" ] && env_pairs+="${env_pairs:+,}PORT=${PORT}"
    [ -n "${REDIS_DB:-}" ] && env_pairs+="${env_pairs:+,}REDIS_DB=${REDIS_DB}"
    [ -n "${REDIS_HOST:-}" ] && env_pairs+="${env_pairs:+,}REDIS_HOST=${REDIS_HOST}"
    [ -n "${REDIS_PASSWORD:-}" ] && env_pairs+="${env_pairs:+,}REDIS_PASSWORD=${REDIS_PASSWORD}"
    [ -n "${REDIS_PORT:-}" ] && env_pairs+="${env_pairs:+,}REDIS_PORT=${REDIS_PORT}"
    [ -n "${LINK:-}" ] && env_pairs+="${env_pairs:+,}LINK=${LINK}"
    [ -n "${BASE_URL:-}" ] && env_pairs+="${env_pairs:+,}BASE_URL=${BASE_URL}"

    if [ -n "$env_pairs" ]; then
        local attempt
        for attempt in 1 2 3 4 5; do
            if aws lambda update-function-configuration \
                --function-name "$LAMBDA_FUNCTION_NAME" \
                --environment "Variables={$env_pairs}" \
                --region "$AWS_REGION" >/dev/null; then
                break
            fi
            log_warning "Resource conflict when updating env. Retrying in 5s (attempt ${attempt}/5)..."
            sleep 5
        done

        log_info "Waiting for Lambda configuration update to complete..."
        aws lambda wait function-updated \
            --function-name "$LAMBDA_FUNCTION_NAME" \
            --region "$AWS_REGION"
        log_success "Environment variables updated"
    else
        log_info "No environment variables to update. Skipping."
    fi

    # Step 2: Update function code (without --publish)
    log_info "Updating Lambda function '$LAMBDA_FUNCTION_NAME' with new image..."
    aws lambda update-function-code \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --image-uri "$image_uri" \
        --region "$AWS_REGION" >/dev/null

    log_info "Waiting for Lambda code update to complete..."
    aws lambda wait function-updated \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --region "$AWS_REGION"

    log_success "Lambda code updated: $LAMBDA_FUNCTION_NAME"
}

# Configure Lambda resources (memory and timeout); ignore errors safely
configure_lambda_resources() {
    log_info "Configuring Lambda memory and timeout..."
    if aws lambda update-function-configuration \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --memory-size 2048 \
        --timeout 30 \
        --region "$AWS_REGION" >/dev/null 2>&1; then
        log_info "Waiting for Lambda configuration update to complete..."
        aws lambda wait function-updated \
            --function-name "$LAMBDA_FUNCTION_NAME" \
            --region "$AWS_REGION"
        log_success "Lambda resources configured (2048 MB memory, 30s timeout)"
    else
        log_warning "Failed to update Lambda resources (memory/timeout). Continuing without change."
    fi
}

# Publish new Lambda version (captures current $LATEST state including env vars)
publish_lambda_version() {
    log_info "Publishing new Lambda version for '$LAMBDA_FUNCTION_NAME'..."
    
    local version_output
    version_output=$(aws lambda publish-version \
        --function-name "$LAMBDA_FUNCTION_NAME" \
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

# Update SQS event source mapping to use only the latest published version
update_sqs_mapping() {
    if [ -z "${PUBLISHED_VERSION:-}" ]; then
        log_warning "No published version available. Skipping SQS mapping update."
        return 0
    fi

    log_info "Updating SQS mapping to use version $PUBLISHED_VERSION..."
    
    # Get SQS queue URL and ARN
    local queue_url
    queue_url=$(aws sqs get-queue-url \
        --queue-name "$SQS_QUEUE_NAME" \
        --region "$AWS_REGION" \
        --query 'QueueUrl' --output text 2>/dev/null || echo "")
    
    if [ -z "$queue_url" ]; then
        log_warning "SQS queue '$SQS_QUEUE_NAME' not found. Skipping SQS mapping update."
        return 0
    fi
    
    local sqs_queue_arn
    sqs_queue_arn=$(aws sqs get-queue-attributes \
        --queue-url "$queue_url" \
        --attribute-names QueueArn \
        --region "$AWS_REGION" \
        --query 'Attributes.QueueArn' --output text 2>/dev/null)
    
    if [ -z "$sqs_queue_arn" ]; then
        log_warning "Failed to get SQS queue ARN. Skipping SQS mapping update."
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
        --function-name "${LAMBDA_FUNCTION_NAME}:${PUBLISHED_VERSION}" \
        --batch-size 10 \
        --maximum-batching-window-in-seconds 5 \
        --region "$AWS_REGION" >/dev/null 2>&1; then
        log_success "SQS mapping updated to use version $PUBLISHED_VERSION"
    else
        log_warning "Failed to create new SQS mapping. Old version may still be active."
    fi
}

# Test the deployed Lambda using a sample SQS event payload
test_lambda() {
    log_info "Preparing Lambda test payload..."

    local payload_file="./lambda-test-payload.json"
    local response_file="./lambda-test-response.json"
    local stdout_log="./lambda-test-stdout.log"
    local stderr_log="./lambda-test-stderr.log"

    rm -f "$payload_file" "$response_file" "$stdout_log" "$stderr_log" || true

    cat > "$payload_file" << 'EOF_PAYLOAD'
{
  "Records": [
    {
      "messageId": "test-message-1",
      "body": "{\"userPrompt\": \"Buy when current price is above EMA 200 and exit when price is below ems 200.\", \"isModification\": false, \"hashKey\": \"dfc9d48a-e0c7-44be-9a65-53508c5a9bb1\", \"userId\": \"2JadAvsboBaLCh6wPbPYmjpsB4F2\"}"
    }
  ]
}
EOF_PAYLOAD

    if command -v python3 >/dev/null 2>&1; then
        if ! python3 -m json.tool < "$payload_file" >/dev/null 2>&1; then
            log_error "Test payload JSON is invalid. Aborting test."
            rm -f "$payload_file" "$response_file" "$stdout_log" "$stderr_log" || true
            return 0
        fi
    fi

    log_info "Invoking Lambda '$LAMBDA_FUNCTION_NAME' for test..."
    if ! aws lambda invoke \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --region "$AWS_REGION" \
        --cli-binary-format raw-in-base64-out \
        --payload fileb://"$payload_file" \
        "$response_file" 1>"$stdout_log" 2>"$stderr_log"; then
        log_error "Lambda invocation failed. See stderr:"
        [ -f "$stderr_log" ] && cat "$stderr_log" || true
        rm -f "$payload_file" "$response_file" "$stdout_log" "$stderr_log" || true
        return 0
    fi

    if [ -s "$response_file" ]; then
        if grep -q "errorMessage" "$response_file"; then
            log_error "Lambda returned an error:"
            cat "$response_file" || true
        else
            log_success "Lambda invoked successfully. Response:"
            cat "$response_file" || true
        fi
    else
        log_error "Lambda response file is empty or missing."
        [ -f "$stderr_log" ] && cat "$stderr_log" || true
    fi

    rm -f "$payload_file" "$response_file" "$stdout_log" "$stderr_log" || true
}

# Main execution
main() {
    log_info "Starting deployment to ECR..."
    
    # Check requirements
    check_requirements
    
    # Setup environment
    setup_environment
    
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
    
    # Ensure Lambda exists (create if not)
    ensure_lambda_exists
    
    # Update Lambda (env vars first, then code)
    update_lambda
    configure_lambda_resources
    
    # Publish new version (captures env vars + code)
    if publish_lambda_version; then
        # Update SQS mapping to use new version
        update_sqs_mapping
    else
        log_warning "Failed to publish version. SQS mapping not updated."
    fi
    
    test_lambda
    
    log_success "Deployment completed successfully!"
    log_info "Image URI: $ECR_REGISTRY/$ECR_REPOSITORY:latest"
    if [ -n "${PUBLISHED_VERSION:-}" ]; then
        log_info "Published version: $PUBLISHED_VERSION"
    fi
}

# Run main function
main "$@"