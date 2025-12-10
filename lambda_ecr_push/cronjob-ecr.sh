#!/bin/bash

# Deploy to ECR Script for Cronjob Lambda
# This script builds and pushes a Docker image to AWS ECR, then updates Lambda function

set -euo pipefail

# Load .env early if running standalone (before using variables)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "$SCRIPT_DIR/.env" ]; then
    set -o allexport
    eval "$(sed 's/\r$//' "$SCRIPT_DIR/.env")"
    set +o allexport
    # Unset GIT_BRANCH from .env to prevent it from overwriting our hardcoded "main" value
    unset GIT_BRANCH
fi

# Configuration
REPO_URL="https://github.com/${GITHUB_ORG}/cronjobs.git"
# GITHUB_TOKEN will be loaded from .env file
TOKENIZED_REPO_URL="https://${GITHUB_TOKEN}@github.com/${GITHUB_ORG}/cronjobs.git"
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.ap-south-1.amazonaws.com"
ECR_REPOSITORY="cronjob"
AWS_REGION="ap-south-1"
REPO_DIR="cronjobs"
# Ensure ECR repository name is lowercase (AWS requirement)
ECR_REPOSITORY="$(echo "$ECR_REPOSITORY" | tr '[:upper:]' '[:lower:]')"
# Default Lambda function name = ECR repo name (can override by exporting LAMBDA_FUNCTION_NAME)
LAMBDA_FUNCTION_NAME="${LAMBDA_FUNCTION_NAME:-$ECR_REPOSITORY}"
# Branch will be set to main AFTER environment loading to prevent .env from overwriting it
IMAGE_TAG="${IMAGE_TAG:-latest}"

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

# Load environment configuration from .env file
setup_environment() {
    log_info "Setting up environment configuration..."
    
    if [ -f "$SCRIPT_DIR/.env" ]; then
        log_info "Loading configuration from $SCRIPT_DIR/.env"
        set -o allexport
        # shellcheck disable=SC1091
        eval "$(sed 's/\r$//' "$SCRIPT_DIR/.env")"
        set +o allexport
        # Unset GIT_BRANCH from .env to prevent it from overwriting our hardcoded "main" value
        unset GIT_BRANCH
    else
        log_warning "Missing $SCRIPT_DIR/.env. Some environment variables may not be set."
    fi
    
    # Validate required variables
    if [ -z "${AWS_ACCOUNT_ID:-}" ]; then
        log_error "AWS_ACCOUNT_ID is not set. Please set it in .env file or environment."
        exit 1
    fi
    
    if [ -z "${DATABASE_URL:-}" ]; then
        log_warning "DATABASE_URL is not set. Lambda function may not work correctly."
    fi
    #test
    # Export variables for Lambda
    export DATABASE_URL
    # Note: AWS_REGION is a reserved Lambda env var - Lambda sets it automatically
    
    log_success "Environment configuration loaded"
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
    log_info "Using git branch: $GIT_BRANCH (hardcoded to main)"
    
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
        log_error "Dockerfile not found. Current dir: $(pwd)"
        ls -la || true
        exit 1
    fi
    
    local image_uri="$ECR_REGISTRY/$ECR_REPOSITORY:$IMAGE_TAG"
    
    # Build Docker image with ARM64 architecture
    log_info "Building image: $image_uri"
    docker buildx build \
        --platform linux/arm64 \
        --load \
        --provenance=false \
        --sbom=false \
        -t "$image_uri" \
        .
    
    log_success "Docker image built successfully"
    
    # Push image to ECR
    log_info "Pushing image to ECR..."
    docker push "$image_uri"
    
    log_success "Image pushed to ECR: $image_uri"
    echo "$image_uri"  # Return image URI for Lambda update
}

# Ensure Lambda function exists, create if not
ensure_lambda_exists() {
    local image_uri="$ECR_REGISTRY/$ECR_REPOSITORY:$IMAGE_TAG"
    
    # Check if Lambda exists
    if aws lambda get-function --function-name "$LAMBDA_FUNCTION_NAME" --region "$AWS_REGION" >/dev/null 2>&1; then
        log_info "Lambda function '$LAMBDA_FUNCTION_NAME' already exists. Skipping creation."
        return 0
    fi
    
    # Lambda doesn't exist, create it
    log_info "Lambda function '$LAMBDA_FUNCTION_NAME' not found. Creating it..."
    
    # Get IAM role ARN (construct from known pattern or use environment variable)
    local role_name="${LAMBDA_ROLE_NAME:-lambda-execution-role}"
    local role_arn="arn:aws:iam::${AWS_ACCOUNT_ID}:role/$role_name"
    
    # Verify role exists
    if ! aws iam get-role --role-name "$role_name" >/dev/null 2>&1; then
        log_error "IAM role '$role_name' not found. Cannot create Lambda."
        log_error "Please create the IAM role or set LAMBDA_ROLE_NAME in .env file."
        exit 1
    fi
    
    # Create Lambda function
    log_info "Creating Lambda function with role: $role_arn"
    aws lambda create-function \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --role "$role_arn" \
        --package-type Image \
        --code "ImageUri=$image_uri" \
        --architectures arm64 \
        --timeout 300 \
        --memory-size 512 \
        --region "$AWS_REGION" >/dev/null
    
    log_info "Waiting for Lambda creation to complete..."
    aws lambda wait function-active \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --region "$AWS_REGION"
    
    log_success "Lambda function '$LAMBDA_FUNCTION_NAME' created successfully."
}

# Update Lambda function code and environment variables
update_lambda() {
    local image_uri="$ECR_REGISTRY/$ECR_REPOSITORY:$IMAGE_TAG"
    
    # Step 1: Set environment variables FIRST (on $LATEST)
    log_info "Setting environment variables on Lambda function '$LAMBDA_FUNCTION_NAME'..."
    local env_pairs=""
    
    [ -n "${DATABASE_URL:-}" ] && env_pairs+="DATABASE_URL=${DATABASE_URL}"
    # Note: AWS_REGION is a reserved Lambda environment variable and cannot be set manually
    # Lambda automatically sets it based on the region where the function is deployed
    
    # Add any other environment variables from .env if needed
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
        --memory-size 512 \
        --timeout 300 \
        --region "$AWS_REGION" >/dev/null 2>&1; then
        log_info "Waiting for Lambda configuration update to complete..."
        aws lambda wait function-updated \
            --function-name "$LAMBDA_FUNCTION_NAME" \
            --region "$AWS_REGION"
        log_success "Lambda resources configured (512 MB memory, 300s timeout)"
    else
        log_warning "Failed to update Lambda resources (memory/timeout). Continuing without change."
    fi
}

# Main execution
main() {
    log_info "Starting deployment to ECR..."
    
    # Check requirements
    check_requirements
    
    # Setup environment
    setup_environment
    
    # Force GIT_BRANCH to main (overwrite any value from .env)
    # This must be set AFTER setup_environment to prevent .env from overwriting it
    GIT_BRANCH="main"
    export GIT_BRANCH
    
    # Update ECR_REGISTRY with loaded AWS_ACCOUNT_ID
    ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
    
    # Setup Git authentication
    setup_git_auth
    
    # Manage repository (clone or update)
    manage_repository
    
    # Setup ECR
    setup_ecr
    
    # Build and push image
    build_and_push_image
    
    # Ensure Lambda exists (create if not)
    ensure_lambda_exists
    
    # Update Lambda (env vars first, then code)
    update_lambda
    configure_lambda_resources
    
    log_success "Deployment completed successfully!"
    log_info "Image URI: $ECR_REGISTRY/$ECR_REPOSITORY:$IMAGE_TAG"
    log_info "Lambda function: $LAMBDA_FUNCTION_NAME"
}

# Run main function
main "$@"

