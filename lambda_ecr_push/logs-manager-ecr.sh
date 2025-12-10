#!/bin/bash

# Deploy to ECR Script for Tusta Logs Manager
# This script builds and pushes a Docker image to AWS ECR, then updates Lambda function

set -euo pipefail

# Configuration
REPO_URL="https://github.com/${GITHUB_ORG}/Tusta-Logs-Manager.git"
# GITHUB_TOKEN will be loaded from .env file
TOKENIZED_REPO_URL="https://${GITHUB_TOKEN}@github.com/${GITHUB_ORG}/Tusta-Logs-Manager.git"
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.ap-south-1.amazonaws.com"
ECR_REPOSITORY="client-logs-manager"
AWS_REGION="ap-south-1"
REPO_DIR="Tusta-Logs-Manager"
CONFIG_FILE="$HOME/.deploy/client-logs-manager.env"
# Branch to use (can override at runtime: GIT_BRANCH=my-branch ~/deploy_to_ecr.sh)
GIT_BRANCH="${GIT_BRANCH:-dev}"

# Ensure ECR repository name is lowercase (AWS requirement)
ECR_REPOSITORY="$(echo "$ECR_REPOSITORY" | tr '[:upper:]' '[:lower:]')"
# Default Lambda function name = ECR repo name (can override by exporting LAMBDA_FUNCTION_NAME)
LAMBDA_FUNCTION_NAME="${LAMBDA_FUNCTION_NAME:-$ECR_REPOSITORY}"
# SQS Queue name for this Lambda (used for version-based SQS mapping)
SQS_QUEUE_NAME="${SQS_QUEUE_NAME:-client-logs-queue}"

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
    LOG_LEVEL=${LOG_LEVEL:-INFO}
    # Map logs manager bucket variable name to avoid collision with other apps
    if [ -n "${S3_BUCKET_NAME_LOGS:-}" ]; then
        S3_BUCKET_NAME="${S3_BUCKET_NAME_LOGS}"
    fi
    export LOG_LEVEL
    export S3_BUCKET_NAME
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
        
        # Fix ownership if running as root
        if [ "$(id -u)" -eq 0 ]; then
            chown -R root:root "$REPO_DIR" 2>/dev/null || true
        fi
        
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
LOG_LEVEL="$LOG_LEVEL"
S3_BUCKET_NAME="$S3_BUCKET_NAME"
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
        --build-arg LOG_LEVEL="$LOG_LEVEL" \
        --build-arg S3_BUCKET_NAME="$S3_BUCKET_NAME" \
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
    [ -n "${LOG_LEVEL:-}" ] && env_pairs+="LOG_LEVEL=${LOG_LEVEL}"
    [ -n "${S3_BUCKET_NAME:-}" ] && env_pairs+="${env_pairs:+,}S3_BUCKET_NAME=${S3_BUCKET_NAME}"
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

# Ensure Lambda function has adequate resources for testing
configure_lambda_resources() {
    log_info "Configuring Lambda function resources for optimal performance..."
    
    aws lambda update-function-configuration \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --timeout 60 \
        --memory-size 2048 \
        --region "$AWS_REGION" >/dev/null 2>&1 || {
        log_warning "Could not update Lambda configuration, continuing with existing settings..."
    }
    
    log_info "Waiting for Lambda configuration update to complete..."
    aws lambda wait function-updated \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --region "$AWS_REGION" 2>/dev/null || true
    
    log_success "Lambda resources configured"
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

# Test Lambda function with sample SQS event
test_lambda() {
    log_info "Testing Lambda function '$LAMBDA_FUNCTION_NAME'..."
    
    local test_payload_file="./lambda-test-payload.json"
    local response_file="./lambda-test-response.json"
    local stdout_log="./lambda-invoke-stdout.log"
    local stderr_log="./lambda-invoke-stderr.log"
    
    rm -f "$test_payload_file" "$response_file" "$stdout_log" "$stderr_log"
    
    cat > "$test_payload_file" << 'EOF'
{
  "Records": [
    {
      "messageId": "test-message-0",
      "receiptHandle": "test-receipt-handle",
      "body": "{\"userId\":\"nIWydhi5LsblN9cX8sVd2HN5q7p2\",\"sessionToken\":\"31b4656e-0ef0-4d28-b72d-7d3b514c6b11\",\"timestamp\":\"2025-08-26T16:54:16+05:30\",\"eventType\":\"LOGIN\",\"eventName\":\"POST /v2/users/login\",\"statusCode\":200,\"message\":\"Login successful\",\"device\":{\"os\":\"Windows 11\",\"browser\":\"Chrome 137.0\",\"isMobile\":false,\"screenResolution\":\"1920x1080\",\"ipAddress\":\"192.14.55.20\"}}",
      "attributes": {
        "ApproximateReceiveCount": "1",
        "SentTimestamp": "1756212078035"
      },
      "messageAttributes": {},
      "md5OfBody": "test",
      "eventSource": "aws:sqs",
      "eventSourceARN": "arn:aws:sqs:ap-south-1:123456789012:tusta-logs-queue",
      "awsRegion": "ap-south-1"
    },
    {
      "messageId": "test-message-1",
      "receiptHandle": "test-receipt-handle",
      "body": "{\"userId\":\"nIWydhi5LsblN9cX8sVd2HN5q7p2\",\"sessionToken\":\"31b4656e-0ef0-4d28-b72d-7d3b514c6b11\",\"timestamp\":\"2025-08-26T16:54:32+05:30\",\"eventType\":\"API_CALL\",\"eventName\":\"POST /v2/ai_prompt/validate_conditions\",\"statusCode\":200,\"message\":\"validateConditions\",\"device\":{\"os\":\"Windows 11\",\"browser\":\"Chrome 137.0\",\"isMobile\":false,\"screenResolution\":\"1920x1080\",\"ipAddress\":\"192.14.55.20\"}}",
      "attributes": {
        "ApproximateReceiveCount": "1",
        "SentTimestamp": "1756212078035"
      },
      "messageAttributes": {},
      "md5OfBody": "test",
      "eventSource": "aws:sqs",
      "eventSourceARN": "arn:aws:sqs:ap-south-1:123456789012:tusta-logs-queue",
      "awsRegion": "ap-south-1"
    }
  ]
}
EOF

    if command -v python3 >/dev/null 2>&1; then
        if ! python3 -m json.tool < "$test_payload_file" >/dev/null 2>&1; then
            log_error "Test payload contains invalid JSON"
            rm -f "$test_payload_file" "$response_file" "$stdout_log" "$stderr_log"
            return 1
        fi
    fi

    log_info "Invoking Lambda function with test payload..."
    if ! aws lambda invoke \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --payload fileb://"$test_payload_file" \
        --cli-binary-format raw-in-base64-out \
        --region "$AWS_REGION" \
        "$response_file" 1>"$stdout_log" 2>"$stderr_log"; then
        log_error "Lambda test failed - invocation command failed"
        [ -f "$stderr_log" ] && log_error "Error details: $(cat "$stderr_log")"
        rm -f "$test_payload_file" "$response_file" "$stdout_log" "$stderr_log"
        return 1
    fi

    if [ -f "$response_file" ] && [ -s "$response_file" ]; then
        local response_content
        response_content="$(cat "$response_file" 2>/dev/null || echo "")"
        if echo "$response_content" | grep -q '"errorMessage"'; then
            log_error "Lambda test failed with error: $response_content"
            rm -f "$test_payload_file" "$response_file" "$stdout_log" "$stderr_log"
            return 1
        else
            log_success "Lambda test completed successfully"
            log_info "Response: $response_content"
        fi
    else
        log_error "Lambda test failed - no response received"
        rm -f "$test_payload_file" "$response_file" "$stdout_log" "$stderr_log"
        return 1
    fi

    rm -f "$test_payload_file" "$response_file" "$stdout_log" "$stderr_log"
    log_success "Lambda test passed successfully"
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
    
    # Configure Lambda resources for testing
    configure_lambda_resources
    
    # Publish new version (captures env vars + code)
    if publish_lambda_version; then
        # Update SQS mapping to use new version
        update_sqs_mapping
    else
        log_warning "Failed to publish version. SQS mapping not updated."
    fi
    
    # Test Lambda function
    test_lambda
    
    log_success "Deployment completed successfully!"
    log_info "Image URI: $ECR_REGISTRY/$ECR_REPOSITORY:latest"
    if [ -n "${PUBLISHED_VERSION:-}" ]; then
        log_info "Published version: $PUBLISHED_VERSION"
    fi
}

# Run main function
main "$@"