#!/bin/bash
# complete_deploy.sh - Complete deployment workflow

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"

# GitHub configuration
GITHUB_USER="${GITHUB_USER:-your-github-username}"
# GITHUB_TOKEN must be provided via environment variable
if [ -z "${GITHUB_TOKEN:-}" ]; then
    echo "Error: GITHUB_TOKEN environment variable is required"
    echo "Please set it before running this script: export GITHUB_TOKEN=your_token"
    exit 1
fi
export GITHUB_TOKEN="${GITHUB_TOKEN}"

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

# Fix Windows CRLF line endings across relevant files
fix_line_endings_all() {
    print_step "Fixing line endings (CRLF -> LF) in scripts and Terraform files"
    find "$ROOT_DIR" -type f \
        \( -name "*.sh" -o -name "*.tf" -o -name ".env" \) \
        -exec sed -i 's/\r$//' {} + || true
}

# Function to check if jq is installed
check_jq() {
    if ! command -v jq &> /dev/null; then
        print_error "jq is not installed. Please install jq first:"
        print_error "  macOS: brew install jq"
        print_error "  Ubuntu/Debian: sudo apt-get install jq"
        print_error "  CentOS/RHEL: sudo yum install jq"
        exit 1
    fi
}

# Step 1: Terraform operations
terraform_deploy() {
    print_step "STEP 1: Terraform Init, Plan & Apply"
    cd "$ROOT_DIR"

    print_step "Running terraform init..."
    if ! terraform init; then
        print_error "Terraform init failed!"
        exit 1
    fi

    print_step "Running terraform plan..."
    if ! terraform plan; then
        print_error "Terraform plan failed!"
        exit 1
    fi

    print_step "Running terraform apply..."
    if ! terraform apply -auto-approve; then
        print_error "Terraform apply failed!"
        exit 1
    fi

    print_success "Terraform deployment completed!"
}

# Step 1.5: Update .env with RDS endpoint
update_env_with_rds() {
    print_step "STEP 1.5: Updating .env with RDS Endpoint"
    cd "$ROOT_DIR"

    print_step "Extracting RDS endpoint from Terraform..."
    if [ ! -f "update_env_with_rds.sh" ]; then
        print_error "update_env_with_rds.sh not found!"
        exit 1
    fi

    chmod +x update_env_with_rds.sh
    if ! ./update_env_with_rds.sh; then
        print_error "Failed to update .env with RDS endpoint!"
        exit 1
    fi

    print_success ".env file updated with RDS endpoint!"
}

# Step 1.6: Update .env with EC2 Elastic IPs
update_env_with_ec2_ips() {
    print_step "STEP 1.6: Updating .env with EC2 Elastic IPs"
    cd "$ROOT_DIR"

    print_step "Extracting EC2 Elastic IPs from Terraform..."
    if [ ! -f "update_env_with_ec2_ips.sh" ]; then
        print_error "update_env_with_ec2_ips.sh not found!"
        exit 1
    fi

    chmod +x update_env_with_ec2_ips.sh
    if ! ./update_env_with_ec2_ips.sh; then
        print_error "Failed to update .env with EC2 Elastic IPs!"
        exit 1
    fi

    print_success ".env file updated with EC2 Elastic IPs!"
}

# Step 1.7: Update Redis Host in ecrpush/.env
update_redis_host() {
    print_step "STEP 1.7: Updating Redis Host in ecrpush/.env"
    cd "$ROOT_DIR"

    print_step "Extracting Redis private DNS from Terraform..."
    if [ ! -f "redis_change.sh" ]; then
        print_error "redis_change.sh not found!"
        exit 1
    fi

    chmod +x redis_change.sh
    if ! ./redis_change.sh; then
        print_error "Failed to update Redis host in ecrpush/.env!"
        exit 1
    fi

    print_success "Redis host updated in ecrpush/.env!"
}

# Step 1.9: Setup Docker Cleanup on All EC2 Instances
setup_docker_cleanup() {
    local ssh_key_file="$1"
    
    # Validate SSH key file
    if [ -z "$ssh_key_file" ] || [ ! -f "$ssh_key_file" ]; then
        print_error "SSH key file not found or invalid: $ssh_key_file"
        exit 1
    fi
    
    print_step "STEP 1.9: Setting up Docker Cleanup on EC2 Instances"
    cd "$ROOT_DIR"

    local aws_region="${AWS_REGION:-ap-south-1}"
    local instance_data
    instance_data=$(terraform output -json ec2_instances 2>/dev/null || {
        print_error "Failed to get EC2 instance data from Terraform output"
        exit 1
    })

    # Private subnet instances (7)
    local private_instances=(
        "tusta_websocket"
        "tusta_backend_node"
        "indicator_systems"
        "system_monitering"
        "order_execution_1"
        "order_execution_2"
        "position_manager"
    )

    # Public subnet instances (2)
    local public_instances=(
        "debezium"
        "tusta_ltp_2"
    )

    local cleanup_script='#!/bin/bash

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

    # Setup for private subnet instances
    for instance_key in "${private_instances[@]}"; do
        local instance_id
        instance_id=$(echo "$instance_data" | jq -r ".${instance_key}.id // empty" 2>/dev/null)
        
        if [ -z "$instance_id" ] || [ "$instance_id" == "null" ]; then
            print_warning "Instance ID not found for $instance_key, skipping"
            continue
        fi

        print_step "Setting up Docker cleanup on $instance_key ($instance_id)..."
        
        # Create a temporary file with the script content for base64 encoding
        local temp_script
        temp_script=$(mktemp)
        echo "$cleanup_script" > "$temp_script"
        local cleanup_script_b64
        cleanup_script_b64=$(base64 -w 0 < "$temp_script" 2>/dev/null || base64 < "$temp_script" | tr -d '\n')
        rm -f "$temp_script"
        
        # Use jq to properly construct the JSON with escaped base64 string
        local params_json
        params_json=$(jq -n \
            --arg b64 "$cleanup_script_b64" \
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
        local params_file
        params_file=$(mktemp)
        echo "$params_json" > "$params_file"
        
        aws ssm send-command \
            --instance-ids "$instance_id" \
            --document-name "AWS-RunShellScript" \
            --parameters file://"$params_file" \
            --region "$aws_region" \
            --output json > /dev/null 2>&1
        
        local ssm_exit_code=$?
        
        # Clean up temp file
        rm -f "$params_file"

        if [ $ssm_exit_code -eq 0 ]; then
            print_success "Docker cleanup setup initiated for $instance_key"
        else
            print_error "Failed to setup Docker cleanup for $instance_key"
        fi
    done

    # Setup for public subnet instances (use SSH instead of SSM)
    for instance_key in "${public_instances[@]}"; do
        local instance_id
        instance_id=$(echo "$instance_data" | jq -r ".${instance_key}.id // empty" 2>/dev/null)
        
        # Get public IP (prefer elastic_ip, fallback to public_ip)
        local instance_ip
        instance_ip=$(echo "$instance_data" | jq -r ".${instance_key}.elastic_ip // .${instance_key}.public_ip // empty" 2>/dev/null)
        
        if [ -z "$instance_id" ] || [ "$instance_id" == "null" ]; then
            print_warning "Instance ID not found for $instance_key, skipping"
            continue
        fi
        
        if [ -z "$instance_ip" ] || [ "$instance_ip" == "null" ]; then
            print_warning "Public IP not found for $instance_key, skipping"
            continue
        fi

        print_step "Setting up Docker cleanup on $instance_key ($instance_ip) via SSH..."
        
        # Use SSH to create script and setup cron (Amazon Linux instances)
        ssh -i "$ssh_key_file" \
            -o StrictHostKeyChecking=no \
            -o UserKnownHostsFile=/dev/null \
            -o ConnectTimeout=30 \
            -o BatchMode=yes \
            -o LogLevel=ERROR \
            ec2-user@$instance_ip << 'SSH_EOF'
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
SSH_EOF

        if [ $? -eq 0 ]; then
            print_success "Docker cleanup setup completed for $instance_key"
        else
            print_error "Failed to setup Docker cleanup for $instance_key"
        fi
    done

    print_success "Docker cleanup setup completed for all instances!"
}

# Step 2: Database Restoration
database_restore() {
    print_step "STEP 2: Restoring Database from Backup"
    cd "$ROOT_DIR"

    print_step "Running database restoration..."
    if [ ! -f "restore_database_auto.sh" ]; then
        print_error "restore_database_auto.sh not found!"
        exit 1
    fi

    chmod +x restore_database_auto.sh
    if ! ./restore_database_auto.sh; then
        print_error "Database restoration failed!"
        exit 1
    fi

    print_success "Database restoration completed!"
}

# Step 2.5: Fix Lambda ECR Push Scripts
fix_lambda_ecr_scripts() {
    print_step "STEP 2.5: Fixing Lambda ECR Push Scripts"
    cd "$ROOT_DIR"

    print_step "Fixing line endings in lambda_ecr_push directory..."
    if [ -d "lambda_ecr_push" ]; then
        cd lambda_ecr_push
        
        # Fix all shell scripts and .env file in the lambda_ecr_push directory
        print_step "Converting Windows line endings to Unix format..."
        sed -i 's/\r$//' *.sh
        sed -i 's/\r$//' .env
        
        # Make sure all scripts are executable
        print_step "Setting executable permissions..."
        chmod +x *.sh
        
        print_success "Lambda ECR push scripts fixed and made executable!"
        cd "$ROOT_DIR"
    else
        print_warning "lambda_ecr_push directory not found, skipping..."
    fi
}

# Step 2.6: Run Lambda ECR Push
lambda_ecr_push() {
    print_step "STEP 2.6: Running Lambda ECR Push"
    cd "$ROOT_DIR"

    print_step "Running Lambda ECR push scripts..."
    if [ ! -f "lambda_ecr_push/run_all_ecr_push.sh" ]; then
        print_error "lambda_ecr_push/run_all_ecr_push.sh not found!"
        exit 1
    fi

    chmod +x lambda_ecr_push/run_all_ecr_push.sh
    if ! ./lambda_ecr_push/run_all_ecr_push.sh; then
        print_error "Lambda ECR push failed!"
        exit 1
    fi

    print_success "Lambda ECR push completed!"
}

# Helper function to update a single repository variable
update_repo_variable() {
    local github_user=$1
    local repo=$2
    local var_name=$3
    local var_value=$4

    local repo_url="https://api.github.com/repos/${github_user}/${repo}"
    local var_url="${repo_url}/actions/variables/${var_name}"
    
    # Check if variable exists
    local get_response
    get_response=$(curl -s -w "\n%{http_code}" \
        -H "Authorization: token ${GITHUB_TOKEN}" \
        -H "Accept: application/vnd.github.v3+json" \
        "${var_url}" 2>/dev/null)
    
    local http_code
    http_code=$(echo "$get_response" | tail -n1)
    
    # Update or create the variable
    local response
    if [ "$http_code" == "200" ]; then
        response=$(curl -s -w "\n%{http_code}" -X PATCH \
            -H "Authorization: token ${GITHUB_TOKEN}" \
            -H "Accept: application/vnd.github.v3+json" \
            -H "Content-Type: application/json" \
            -d "{\"name\":\"${var_name}\",\"value\":\"${var_value}\"}" \
            "${var_url}" 2>/dev/null)
    else
        response=$(curl -s -w "\n%{http_code}" -X POST \
            -H "Authorization: token ${GITHUB_TOKEN}" \
            -H "Accept: application/vnd.github.v3+json" \
            -H "Content-Type: application/json" \
            -d "{\"name\":\"${var_name}\",\"value\":\"${var_value}\"}" \
            "${repo_url}/actions/variables" 2>/dev/null)
    fi
    
    http_code=$(echo "$response" | tail -n1)

    if [ "$http_code" == "204" ] || [ "$http_code" == "201" ]; then
        return 0
    else
        return 1
    fi
}

# Step 1.8: Update GitHub Repository Variables with EC2 Instance IDs
update_github_repo_variables() {
    print_step "STEP 1.8: Updating GitHub Repository Variables with EC2 Instance IDs"
    cd "$ROOT_DIR"

    if [ -z "$GITHUB_TOKEN" ]; then
        print_error "GITHUB_TOKEN is required!"
        exit 1
    fi

    local env="${1:-smc}"
    local github_user="${GITHUB_USER:-hemangmonga}"

    print_step "Extracting EC2 instance IDs from Terraform..."
    local instance_data
    instance_data=$(terraform output -json ec2_instances 2>/dev/null || {
        print_error "Failed to get EC2 instance data from Terraform output"
        exit 1
    })

    declare -A repo_instance_map=(
        ["Tusta-Indicator-System-New"]="indicator_systems"
        ["tusta-postgres-listeners"]="debezium"
        ["Tusta-Backend-Node"]="tusta_backend_node"
        ["Tusta-Backend-Fastapi"]="tusta_backend_node"
        ["Tusta-Order-Manager"]="order_execution_1"
        ["Tusta-LTP-Websocket"]="tusta_ltp_2"
        ["Tusta-Position-Manager-Microservices"]="position_manager"
    )

    local success_count=0
    local fail_count=0

    for repo in "${!repo_instance_map[@]}"; do
        local instance_key="${repo_instance_map[$repo]}"
        local instance_id
        instance_id=$(echo "$instance_data" | jq -r ".${instance_key}.id // empty" 2>/dev/null)
        
        if [ -z "$instance_id" ] || [ "$instance_id" == "null" ]; then
            print_warning "Instance ID not found for $instance_key, skipping $repo"
            fail_count=$((fail_count + 1))
            continue
        fi

        if update_repo_variable "$github_user" "$repo" "EC2_INSTANCE_ID" "$instance_id"; then
            print_success "Updated $repo with instance ID $instance_id"
            success_count=$((success_count + 1))
        else
            print_error "Failed to update $repo"
            fail_count=$((fail_count + 1))
        fi
        
        sleep 1
    done

    if [ $fail_count -gt 0 ]; then
        print_warning "Failed to update $fail_count repo(s)"
        return 1
    fi

    print_success "All repository variables updated successfully!"
}

# Helper function to wait for EC2 instances to be ready for SSM
wait_for_instances_ready() {
    print_step "Waiting for EC2 instances to be ready for SSM..."
    cd "$ROOT_DIR"

    local aws_region="${AWS_REGION:-ap-south-1}"

    local instance_data
    instance_data=$(terraform output -json ec2_instances 2>/dev/null || {
        print_error "Failed to get EC2 instance data from Terraform output"
        exit 1
    })

    # Get all unique instance IDs
    local instance_ids
    instance_ids=$(echo "$instance_data" | jq -r '.[].id' | sort -u)

    local max_wait=120  # 2 minutes max
    local elapsed=0
    local check_interval=30  # Check every 30 seconds

    print_step "Waiting for instances to be in 'running' state and SSM ready..."
    
    while [ $elapsed -lt $max_wait ]; do
        local all_ready=true
        
        for instance_id in $instance_ids; do
            if [ -z "$instance_id" ] || [ "$instance_id" == "null" ]; then
                continue
            fi

            # Check instance state
            local state
            state=$(aws ec2 describe-instance-status --instance-ids "$instance_id" \
                --region "$aws_region" \
                --query 'InstanceStatuses[0].InstanceState.Name' \
                --output text 2>/dev/null || echo "pending")

            if [ "$state" != "running" ]; then
                print_step "Instance $instance_id is in state: $state (waiting...)"
                all_ready=false
                continue
            fi

            # Check if SSM can reach the instance
            local ssm_status
            ssm_status=$(aws ssm describe-instance-information \
                --region "$aws_region" \
                --filters "Key=InstanceIds,Values=$instance_id" \
                --query 'InstanceInformationList[0].PingStatus' \
                --output text 2>/dev/null || echo "Inactive")

            if [ "$ssm_status" != "Online" ]; then
                print_step "Instance $instance_id SSM status: $ssm_status (waiting...)"
                all_ready=false
            fi
        done

        if [ "$all_ready" = true ]; then
            print_success "All instances are ready for SSM!"
            return 0
        fi

        print_step "Waiting... ($elapsed/$max_wait seconds)"
        sleep $check_interval
        elapsed=$((elapsed + check_interval))
    done

    print_warning "Timeout waiting for instances to be ready. Proceeding anyway..."
    return 0
}

# Step 2.7: Deploy All Repos
deploy_all_repos() {
    print_step "STEP 2.7: Deploying All Repositories"
    cd "$ROOT_DIR"

    local env="${1:-smc}"

    print_step "Running github-deploy.sh..."
    if [ ! -f "github-deploy.sh" ]; then
        print_error "github-deploy.sh not found!"
        exit 1
    fi

    chmod +x github-deploy.sh
    if ! ./github-deploy.sh "$env"; then
        print_error "Deploy all repos failed!"
        exit 1
    fi

    print_success "Deploy all repos completed!"
}

# Step 2.8: ALB/ASG Setup
alb_asg_setup() {
    print_step "STEP 2.8: ALB/ASG Setup"
    cd "$ROOT_DIR"

    print_step "ALB, Target Groups, Launch Templates, and Auto Scaling Groups have been created during Terraform deployment."
    print_step "Waiting for ASG instances to be healthy..."

    local aws_region="${AWS_REGION:-ap-south-1}"
    local max_wait=300  # 5 minutes max
    local elapsed=0
    local check_interval=30  # Check every 30 seconds

    # Wait for ALB to be active
    print_step "Waiting for ALB to be active..."
    local alb_arn
    alb_arn=$(terraform output -raw alb_arn 2>/dev/null || echo "")
    
    if [ -n "$alb_arn" ]; then
        while [ $elapsed -lt $max_wait ]; do
            local alb_state
            alb_state=$(aws elbv2 describe-load-balancers --load-balancer-arns "$alb_arn" \
                --region "$aws_region" \
                --query 'LoadBalancers[0].State.Code' \
                --output text 2>/dev/null || echo "unknown")

            if [ "$alb_state" == "active" ]; then
                print_success "ALB is active!"
                break
            fi

            print_step "ALB state: $alb_state (waiting...)"
            sleep $check_interval
            elapsed=$((elapsed + check_interval))
        done

        # Get ALB DNS name
        local alb_dns
        alb_dns=$(terraform output -raw alb_dns 2>/dev/null || echo "")
        if [ -n "$alb_dns" ]; then
            print_success "ALB DNS: $alb_dns"
        fi
    fi

    print_success "ALB/ASG setup completed!"
}


# Step 3: ECR Push
ecr_push() {
    print_step "STEP 3: Pushing Images to ECR"
    cd "$ROOT_DIR"

    print_step "Running ECR push scripts..."
    if [ ! -f "run_ecrpush_all.sh" ]; then
        print_error "run_ecrpush_all.sh not found!"
        exit 1
    fi

    chmod +x run_ecrpush_all.sh
    if ! ./run_ecrpush_all.sh; then
        print_error "ECR push failed!"
        exit 1
    fi

    print_success "ECR push completed!"
}

# Step 4: Deploy to EC2
ec2_deploy() {
    print_step "STEP 4: Deploying Latest Images to EC2"
    cd "$ROOT_DIR"

    print_step "Running EC2 deployment..."
    if [ ! -f "deploy_latest_images.sh" ]; then
        print_error "deploy_latest_images.sh not found!"
        exit 1
    fi

    chmod +x deploy_latest_images.sh
    if ! ./deploy_latest_images.sh; then
        print_error "EC2 deployment failed!"
        exit 1
    fi

    print_success "EC2 deployment completed!"
}

# Main function
main() {
    print_step "🚀 STARTING COMPLETE DEPLOYMENT WORKFLOW 🚀"
    
    local deploy_env="${1:-smc}"
    
    # Check prerequisites
    check_jq
    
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
    
    # Ensure Unix line endings before running any tools
    fix_line_endings_all

    # Run all steps
    terraform_deploy
    update_env_with_rds
    update_env_with_ec2_ips
    update_redis_host
    database_restore
    fix_lambda_ecr_scripts
    setup_docker_cleanup "$SSH_KEY_FILE"
    lambda_ecr_push
    update_github_repo_variables "$deploy_env"
    wait_for_instances_ready
    #ecr_push
    #ec2_deploy
    deploy_all_repos "$deploy_env"
    alb_asg_setup
    
    print_step "🎉 COMPLETE DEPLOYMENT SUCCESSFUL! 🎉"
    echo "All services have been deployed and are running on your EC2 instances."
    echo ""
    echo "Next steps:"
    echo "  - Check status: ./deploy_latest_images.sh --status"
    echo "  - View logs: SSH into instances and check docker logs"
    echo "  - Monitor services: Check application endpoints"
}

# Run main function
main "$@"