#!/bin/bash
# Script to update REDIS_HOST in ecrpush/.env with Redis EC2 instance private DNS name

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="${ROOT_DIR}/ecrpush/.env"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

# Check if Terraform is available
if ! command -v terraform &> /dev/null; then
    log_error "Terraform is not installed or not in PATH"
    exit 1
fi

# Check if jq is available
if ! command -v jq &> /dev/null; then
    log_error "jq is not installed. Please install jq for JSON parsing"
    exit 1
fi

# Check if we're in the right directory (should have terraform files)
if [ ! -f "${ROOT_DIR}/main.tf" ]; then
    log_error "main.tf not found. Please run this script from the terraform directory"
    exit 1
fi

# Get Redis instance private DNS name from Terraform output
log_info "Getting Redis instance private DNS name from Terraform output..."

cd "$ROOT_DIR"

# Get EC2 instances output
INSTANCE_DATA=$(terraform output -json ec2_instances 2>/dev/null || {
    log_error "Failed to get EC2 instance data from Terraform output"
    log_info "Make sure Terraform has been applied and Redis instance exists"
    exit 1
})

# Extract Redis private DNS name
REDIS_PRIVATE_DNS=$(echo "$INSTANCE_DATA" | jq -r '.redis.private_dns // empty')

if [ -z "$REDIS_PRIVATE_DNS" ] || [ "$REDIS_PRIVATE_DNS" = "null" ]; then
    log_error "Could not find Redis private DNS name in Terraform output"
    log_info "Terraform output:"
    echo "$INSTANCE_DATA" | jq '.redis'
    exit 1
fi

log_success "Found Redis private DNS: $REDIS_PRIVATE_DNS"

# Ensure ecrpush/.env file exists
if [ ! -f "$ENV_FILE" ]; then
    log_warning "ENV file not found at $ENV_FILE, creating it..."
    mkdir -p "$(dirname "$ENV_FILE")"
    touch "$ENV_FILE"
fi

# Backup the original file
BACKUP_FILE="${ENV_FILE}.backup.$(date +%Y%m%d_%H%M%S)"
cp "$ENV_FILE" "$BACKUP_FILE"
log_info "Backed up original .env to: $BACKUP_FILE"

# Update or add REDIS_HOST in the .env file
if grep -q '^REDIS_HOST=' "$ENV_FILE"; then
    # Update existing REDIS_HOST
    if [[ "$OSTYPE" == "darwin"* ]]; then
        # macOS
        sed -i '' "s|^REDIS_HOST=.*|REDIS_HOST=$REDIS_PRIVATE_DNS|" "$ENV_FILE"
    else
        # Linux
        sed -i "s|^REDIS_HOST=.*|REDIS_HOST=$REDIS_PRIVATE_DNS|" "$ENV_FILE"
    fi
    log_success "Updated REDIS_HOST in $ENV_FILE"
else
    # Add REDIS_HOST if it doesn't exist
    echo "REDIS_HOST=$REDIS_PRIVATE_DNS" >> "$ENV_FILE"
    log_success "Added REDIS_HOST to $ENV_FILE"
fi

# Show the updated value
log_info "Updated REDIS_HOST value:"
grep "^REDIS_HOST=" "$ENV_FILE" || log_warning "REDIS_HOST not found in file (this shouldn't happen)"

log_success "Redis host update completed successfully!"
log_info "Redis private DNS: $REDIS_PRIVATE_DNS"

