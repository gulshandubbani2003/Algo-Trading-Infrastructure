#!/bin/bash

# Deploy to ECR Script for Tusta Condition Validator
# This script builds and pushes a Docker image to AWS ECR and exits

set -euo pipefail

# Configuration
REPO_URL="https://github.com/${GITHUB_ORG}/Tusta-Condition-Validator.git"
# GITHUB_TOKEN will be loaded from .env file
TOKENIZED_REPO_URL="https://${GITHUB_TOKEN}@github.com/${GITHUB_ORG}/Tusta-Condition-Validator.git"
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.ap-south-1.amazonaws.com"
ECR_REPOSITORY="client-condition-validator"
AWS_REGION="ap-south-1"
REPO_DIR="Tusta-Condition-Validator"
CONFIG_FILE="$HOME/.deploy/client-condition-validator.env"
# Branch to use (can override at runtime: GIT_BRANCH=my-branch ~/deploy_to_ecr.sh)
GIT_BRANCH="${GIT_BRANCH:-dev}"

# Ensure ECR repository name is lowercase and derive default Lambda name
ECR_REPOSITORY="$(echo "$ECR_REPOSITORY" | tr '[:upper:]' '[:lower:]')"
LAMBDA_FUNCTION_NAME="${LAMBDA_FUNCTION_NAME:-client-condition-validator}"
# SQS Queue name for this Lambda (used for version-based SQS mapping)
SQS_QUEUE_NAME="${SQS_QUEUE_NAME:-client-validate-conditions}"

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
    # Export only required env vars for Condition Validator
    export GEMINI_API_KEY
    export GEMINI_MODEL
    export BASE_URL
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
        
        # Ensure repo is safe for git and expand refspec to all branches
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
GEMINI_API_KEY="$GEMINI_API_KEY"
GEMINI_MODEL="$GEMINI_MODEL"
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
        --build-arg GEMINI_API_KEY="$GEMINI_API_KEY" \
        --build-arg GEMINI_MODEL="$GEMINI_MODEL" \
        --provenance=false \
        --sbom=false \
        -t "$image_uri" \
        .
    else
      docker buildx build \
        --platform linux/arm64 \
        --load \
        --build-arg GEMINI_API_KEY="$GEMINI_API_KEY" \
        --build-arg GEMINI_MODEL="$GEMINI_MODEL" \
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
update_lambda_with_image_and_env() {
    local image_uri="$ECR_REGISTRY/$ECR_REPOSITORY:latest"
    local fn_name="$LAMBDA_FUNCTION_NAME"

    # Step 1: Set environment variables FIRST (on $LATEST)
    log_info "Setting environment variables on Lambda function '$fn_name'..."
    local env_pairs=""
    [ -n "${GEMINI_API_KEY:-}" ] && env_pairs+="GEMINI_API_KEY=${GEMINI_API_KEY}"
    [ -n "${GEMINI_MODEL:-}" ] && env_pairs+="${env_pairs:+,}GEMINI_MODEL=${GEMINI_MODEL}"
    [ -n "${BASE_URL:-}" ] && env_pairs+="${env_pairs:+,}BASE_URL=${BASE_URL}"

    if [ -n "$env_pairs" ]; then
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
        log_success "Environment variables updated"
    else
        log_info "No environment variables to update. Skipping."
    fi

    # Step 2: Update function code (without --publish)
    log_info "Updating Lambda function code for '$fn_name' to image: $image_uri"
    aws lambda update-function-code \
        --function-name "$fn_name" \
        --image-uri "$image_uri" \
        --region "$AWS_REGION" >/dev/null

    log_info "Waiting for Lambda code update to complete..."
    aws lambda wait function-updated \
        --function-name "$fn_name" \
        --region "$AWS_REGION"

    log_success "Lambda code updated: $fn_name"
}

# Configure Lambda resources (timeout and memory)
configure_lambda_resources() {
    local fn_name="$LAMBDA_FUNCTION_NAME"
    log_info "Configuring Lambda resources (timeout 30s, memory 2048 MB) for '$fn_name'..."

    if aws lambda update-function-configuration \
        --function-name "$fn_name" \
        --timeout 30 \
        --memory-size 2048 \
        --region "$AWS_REGION" >/dev/null 2>&1; then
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
    local stdout_log="lambda-invoke-stdout.log"
    local stderr_log="lambda-invoke-stderr.log"

    # Ensure old files are removed
    rm -f "./$payload_file" "./$response_file" "$stdout_log" "$stderr_log" 2>/dev/null || true

    log_info "Writing test payload to ./$payload_file"
    cat > "./$payload_file" << 'EOF'
{
  "Records": [
    {
      "body": "{\"condition\":{\"operation\":\"and\",\"conditions\":[{\"left\":{\"indicator\":\"sma\",\"candleOffset\":0},\"right\":{\"indicator\":\"sma\",\"candleOffset\":1},\"operation\":\"equal\"}]},\"hashKey\":\"2e735776ccd1377954287bfd206cbbe7\"}",
      "messageId": "12345"
    }
  ]
}
EOF

    # Validate JSON if python3 is available
    if command -v python3 >/dev/null 2>&1; then
        if ! python3 -m json.tool < "./$payload_file" >/dev/null 2>&1; then
            log_error "Test payload JSON is invalid. Aborting Lambda test."
            rm -f "./$payload_file" "./$response_file" "$stdout_log" "$stderr_log" 2>/dev/null || true
            return
        fi
    fi

    log_info "Invoking Lambda '$fn_name' for test..."
    if ! aws lambda invoke \
        --function-name "$fn_name" \
        --region "$AWS_REGION" \
        --cli-binary-format raw-in-base64-out \
        --payload fileb://"$payload_file" \
        "$response_file" 1>"$stdout_log" 2>"$stderr_log"; then
        log_error "Lambda invoke command failed. Stderr: $(cat "$stderr_log" 2>/dev/null || true)"
        rm -f "./$payload_file" "./$response_file" "$stdout_log" "$stderr_log" 2>/dev/null || true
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
    rm -f "./$payload_file" "./$response_file" "$stdout_log" "$stderr_log" 2>/dev/null || true
}

# Publish new Lambda version (captures current $LATEST state including env vars)
publish_lambda_version() {
    local fn_name="$LAMBDA_FUNCTION_NAME"
    log_info "Publishing new Lambda version for '$fn_name'..."
    
    local version_output
    version_output=$(aws lambda publish-version \
        --function-name "$fn_name" \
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

    # Ensure Lambda exists (create if not)
    ensure_lambda_exists

    # Update Lambda (env vars first, then code)
    update_lambda_with_image_and_env

    # Configure resources
    configure_lambda_resources

    # Publish new version (captures env vars + code)
    if publish_lambda_version; then
        # Update SQS mapping to use new version
        update_sqs_mapping
    else
        log_warning "Failed to publish version. SQS mapping not updated."
    fi

    # Test invocation
    test_lambda

    log_success "Deployment completed successfully!"
    log_info "Image URI: $ECR_REGISTRY/$ECR_REPOSITORY:latest"
    if [ -n "${PUBLISHED_VERSION:-}" ]; then
        log_info "Published version: $PUBLISHED_VERSION"
    fi
}

# Run main function
main "$@"