#!/bin/bash
# test_docker_cleanup.sh - Test Docker cleanup setup on individual instances

set -euo pipefail

# Ensure non-interactive mode
export DEBIAN_FRONTEND=noninteractive
export AWS_PAGER=""

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_step() {
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE} $1${NC}"
    echo -e "${BLUE}========================================${NC}"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

# Auto-detect SSH key file (.pem file in current directory)
SSH_KEY_FILE=$(find "$ROOT_DIR" -maxdepth 1 -name "*.pem" -type f | head -n 1)

if [ -z "$SSH_KEY_FILE" ]; then
    print_error "No .pem file found in current directory!"
    print_error "Please ensure a .pem key file exists in the current directory"
    exit 1
fi

print_success "Using SSH key: $SSH_KEY_FILE"

# Set correct permissions for SSH key
chmod 400 "$SSH_KEY_FILE"

# Check if instance ID and subnet type are provided
if [ $# -lt 2 ]; then
    print_error "Usage: $0 <instance_id> <subnet_type>"
    echo ""
    echo "Arguments:"
    echo "  instance_id  - AWS EC2 instance ID (e.g., i-0123456789abcdef0)"
    echo "  subnet_type  - 'private' or 'public'"
    echo ""
    echo "Examples:"
    echo "  $0 i-0123456789abcdef0 private  # Test SSM on private subnet instance"
    echo "  $0 i-0123456789abcdef0 public   # Test SSH on public subnet instance"
    exit 1
fi

INSTANCE_ID="$1"
SUBNET_TYPE="$2"
AWS_REGION="${AWS_REGION:-ap-south-1}"

if [ "$SUBNET_TYPE" != "private" ] && [ "$SUBNET_TYPE" != "public" ]; then
    print_error "Invalid subnet_type: $SUBNET_TYPE"
    print_error "Must be 'private' or 'public'"
    exit 1
fi

print_step "Testing Docker Cleanup Setup"
print_info "Instance ID: $INSTANCE_ID"
print_info "Subnet Type: $SUBNET_TYPE"
print_info "AWS Region: $AWS_REGION"

# Cleanup script content
CLEANUP_SCRIPT='#!/bin/bash

# Docker Cleanup Script
LOG_FILE="$HOME/docker-cleanup.log"

log_message() {
    echo "[$(date '\''+%Y-%m-%d %H:%M:%S'\'')] $1" | tee -a "$LOG_FILE"
}

log_message "=========================================="
log_message "Starting Docker Cleanup"
log_message "=========================================="

log_message "Pruning unused Docker images..."
docker image prune -a -f >> "$LOG_FILE" 2>&1
[ $? -eq 0 ] && log_message "✓ Image pruning completed" || log_message "✗ Image pruning failed"

log_message "Pruning Docker system..."
docker system prune -af --volumes >> "$LOG_FILE" 2>&1
[ $? -eq 0 ] && log_message "✓ System pruning completed" || log_message "✗ System pruning failed"

log_message "Current Docker disk usage:"
docker system df >> "$LOG_FILE" 2>&1

log_message "=========================================="
log_message "Docker Cleanup Completed"
log_message "=========================================="'

if [ "$SUBNET_TYPE" == "private" ]; then
    # Use SSM for private subnet instance
    print_step "Setting up Docker cleanup via SSM (Private Subnet)..."
    
    # Create a temporary file with the script content for base64 encoding
    TEMP_SCRIPT=$(mktemp)
    echo "$CLEANUP_SCRIPT" > "$TEMP_SCRIPT"
    CLEANUP_SCRIPT_B64=$(base64 -w 0 < "$TEMP_SCRIPT" 2>/dev/null || base64 < "$TEMP_SCRIPT" | tr -d '\n')
    rm -f "$TEMP_SCRIPT"
    
    # Use jq to properly construct the JSON with escaped base64 string
    PARAMS_JSON=$(jq -n \
        --arg b64 "$CLEANUP_SCRIPT_B64" \
        '{
          "commands": [
            "cd /home/ssm-user",
            ("echo '"'"'" + $b64 + "'"'"' | base64 -d > /home/ssm-user/docker-cleanup.sh"),
            "chmod +x /home/ssm-user/docker-cleanup.sh",
            "chown ssm-user:ssm-user /home/ssm-user/docker-cleanup.sh",
            "if ! command -v crontab &> /dev/null || ! rpm -q cronie &> /dev/null; then sudo yum install cronie -y; else echo '"'"'cronie already installed'"'"'; fi",
            "sudo systemctl enable crond || true",
            "sudo systemctl start crond || true",
            "sudo -u ssm-user bash -c '"'"'(crontab -l 2>/dev/null | grep -v docker-cleanup.sh; echo \"0 9 * * * /home/ssm-user/docker-cleanup.sh\") | crontab -'"'"'",
            "ls -la /home/ssm-user/docker-cleanup.sh",
            "sudo -u ssm-user crontab -l | grep docker-cleanup || echo '"'"'Cron job not found'"'"'"
          ]
        }')
    
    # Write to temp file and use it
    PARAMS_FILE=$(mktemp)
    echo "$PARAMS_JSON" > "$PARAMS_FILE"
    
    aws ssm send-command \
        --instance-ids "$INSTANCE_ID" \
        --document-name "AWS-RunShellScript" \
        --parameters file://"$PARAMS_FILE" \
        --region "$AWS_REGION" \
        --output json > /tmp/ssm_command_output.json 2>&1
    
    # Clean up temp file
    rm -f "$PARAMS_FILE"
    
    SSM_EXIT_CODE=$?
    
    if [ $SSM_EXIT_CODE -eq 0 ]; then
        COMMAND_ID=$(jq -r '.Command.CommandId' /tmp/ssm_command_output.json 2>/dev/null || echo "")
        if [ -n "$COMMAND_ID" ] && [ "$COMMAND_ID" != "null" ]; then
            print_success "SSM command sent successfully!"
            print_info "Command ID: $COMMAND_ID"
            print_info "Waiting 5 seconds for command to execute..."
            sleep 5
            print_info "To check output: aws ssm get-command-invocation --command-id $COMMAND_ID --instance-id $INSTANCE_ID --region $AWS_REGION"
        else
            print_warning "SSM command sent but could not extract Command ID"
            print_info "Check /tmp/ssm_command_output.json for details"
        fi
    else
        print_error "Failed to send SSM command (exit code: $SSM_EXIT_CODE)"
        if [ -f /tmp/ssm_command_output.json ]; then
            print_info "Error details:"
            cat /tmp/ssm_command_output.json | head -20
        fi
        exit 1
    fi
    
else
    # Use SSH for public subnet instance
    print_step "Getting public IP for instance..."
    
    INSTANCE_IP=$(AWS_PAGER="" aws ec2 describe-instances \
        --instance-ids "$INSTANCE_ID" \
        --region "$AWS_REGION" \
        --query 'Reservations[0].Instances[0].PublicIpAddress' \
        --output text 2>/dev/null || echo "")
    
    if [ -z "$INSTANCE_IP" ] || [ "$INSTANCE_IP" == "None" ]; then
        print_error "Failed to get public IP for instance $INSTANCE_ID"
        print_error "Make sure the instance has a public IP address"
        exit 1
    fi
    
    print_success "Public IP: $INSTANCE_IP"
    print_step "Setting up Docker cleanup via SSH (Public Subnet)..."
    
    # Use SSH to create script and setup cron (non-interactive)
    ssh -i "$SSH_KEY_FILE" \
        -o StrictHostKeyChecking=no \
        -o UserKnownHostsFile=/dev/null \
        -o ConnectTimeout=30 \
        -o BatchMode=yes \
        -o LogLevel=ERROR \
        ec2-user@$INSTANCE_IP << 'SSH_EOF'
cat > ~/docker-cleanup.sh << 'SCRIPT_EOF'
#!/bin/bash

# Docker Cleanup Script
LOG_FILE="$HOME/docker-cleanup.log"

log_message() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

log_message "=========================================="
log_message "Starting Docker Cleanup"
log_message "=========================================="

log_message "Pruning unused Docker images..."
docker image prune -a -f >> "$LOG_FILE" 2>&1
[ $? -eq 0 ] && log_message "✓ Image pruning completed" || log_message "✗ Image pruning failed"

log_message "Pruning Docker system..."
docker system prune -af --volumes >> "$LOG_FILE" 2>&1
[ $? -eq 0 ] && log_message "✓ System pruning completed" || log_message "✗ System pruning failed"

log_message "Current Docker disk usage:"
docker system df >> "$LOG_FILE" 2>&1

log_message "=========================================="
log_message "Docker Cleanup Completed"
log_message "=========================================="
SCRIPT_EOF

chmod +x ~/docker-cleanup.sh
if ! command -v crontab &> /dev/null || ! rpm -q cronie &> /dev/null; then
    echo "Installing cronie..."
    sudo yum install cronie -y
else
    echo "cronie already installed"
fi
sudo systemctl enable crond || true
sudo systemctl start crond || true
(crontab -l 2>/dev/null | grep -v docker-cleanup.sh; echo "0 9 * * * $HOME/docker-cleanup.sh") | crontab -

echo "=== Setup Verification ==="
ls -la ~/docker-cleanup.sh
echo ""
echo "=== Cron Jobs ==="
crontab -l | grep docker-cleanup || echo "Cron job not found"
echo ""
echo "=== Cron Service Status ==="
sudo systemctl status crond --no-pager || true
SSH_EOF

    if [ $? -eq 0 ]; then
        print_success "Docker cleanup setup completed via SSH!"
        print_info "Script created at: ~/docker-cleanup.sh"
        print_info "Cron job scheduled: Daily at 9:00 AM"
    else
        print_error "Failed to setup Docker cleanup via SSH"
        exit 1
    fi
fi

print_step "Test Completed!"
print_info "To verify on the instance:"
print_info "  - Check script: ls -la ~/docker-cleanup.sh"
print_info "  - Check cron: crontab -l"
print_info "  - Test script: ~/docker-cleanup.sh"
print_info "  - Check logs: cat ~/docker-cleanup.log"

