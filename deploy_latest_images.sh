#!/bin/bash
# deploy_latest_images.sh - Simple script to pull latest images and restart services

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

# Configuration
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
KEY_FILE="${ROOT_DIR}/test.pem"
AWS_REGION="ap-south-1"

# Load environment variables
if [ -f "${ROOT_DIR}/.env" ]; then
    set -a
    . "${ROOT_DIR}/.env"
    set +a
fi

# Require AWS_ACCOUNT_ID from .env (or environment) and build ECR_REGISTRY afterward
AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:?AWS_ACCOUNT_ID not set. Define it in ${ROOT_DIR}/.env}"
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

# Function to check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    if [ ! -f "$KEY_FILE" ]; then
        print_error "SSH key file not found: $KEY_FILE"
        exit 1
    fi
    
    chmod 400 "$KEY_FILE"
    
    if ! command -v terraform &> /dev/null; then
        print_error "Terraform is not installed"
        exit 1
    fi
    
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed"
        exit 1
    fi
    
    if ! command -v jq &> /dev/null; then
        print_error "jq is not installed. Please install jq for JSON parsing"
        exit 1
    fi
    
    print_success "All prerequisites met!"
}

# Function to get EC2 instance IPs
get_instance_ips() {
    print_status "Getting EC2 instance IPs from Terraform output..."
    
    cd "$ROOT_DIR"
    
    INSTANCE_DATA=$(terraform output -json ec2_instances 2>/dev/null || {
        print_error "Failed to get EC2 instance data from Terraform output"
        exit 1
    })
    
    # Get all instances with IPs
    while IFS='|' read -r name ip; do
        if [ "$ip" != "null" ] && [ -n "$ip" ]; then
            echo "$name|$ip"
        fi
    done <<< "$(echo "$INSTANCE_DATA" | jq -r 'to_entries[] | "\(.key)|\(.value.elastic_ip // .value.public_ip // empty)"')"
}

# Function to get ECR login token
get_ecr_login() {
    print_status "Getting ECR login token..."
    
    ECR_LOGIN=$(aws ecr get-login-password --region "$AWS_REGION" 2>/dev/null || {
        print_error "Failed to get ECR login token"
        exit 1
    })
    
    echo "$ECR_LOGIN"
}

# Function to deploy to a single instance
deploy_to_instance() {
    local instance_name="$1"
    local instance_ip="$2"
    local ecr_login="$3"
    
    print_status "Deploying to $instance_name ($instance_ip)..."
    
    # Create deployment script for this instance
    cat > /tmp/deploy_${instance_name}.sh << DEPLOY_SCRIPT
#!/bin/bash
set -euo pipefail

echo "=== Deploying to $instance_name ==="

# Login to ECR using EC2 instance's IAM role
echo "Logging into ECR..."
aws ecr get-login-password --region ap-south-1 | docker login --username AWS --password-stdin $ECR_REGISTRY

# Stop all running containers
echo "Stopping existing containers..."
docker stop \$(docker ps -q) 2>/dev/null || true
docker rm \$(docker ps -aq) 2>/dev/null || true

# Clean up unused images
echo "Cleaning up unused images..."
docker image prune -f

# Pull and run the appropriate images based on instance type
case "$instance_name" in
    "tusta_websocket")
        echo "Pulling and running WebSocket services..."
        docker pull $ECR_REGISTRY/apt-websocket-manager:latest
        docker pull $ECR_REGISTRY/apt-websocket-server:latest
        docker run -d --name websocket-manager --restart unless-stopped -p 3000:3000 $ECR_REGISTRY/apt-websocket-manager:latest
        docker run -d --name websocket-server --restart unless-stopped -p 8080:8080 $ECR_REGISTRY/apt-websocket-server:latest
        ;;
    "debezium")
        echo "Running Debezium setup scripts..."
        # Make scripts executable
        chmod +x /tmp/debezium*.sh
        
        # Run the robust setup script (which includes everything)
        echo "Running Debezium robust setup script..."
        sudo bash /tmp/debezium_robust.sh
        
        # Also run the combined script as backup
        echo "Running Debezium combined setup script..."
        sudo bash /tmp/debezium_combined.sh
        
        echo "✅ Debezium setup completed!"
        ;;
    "tusta_backend_node")
        echo "Running Backend setup script..."
        sudo bash /tmp/tusta_backend_node.sh
        echo "✅ Backend setup completed!"
        ;;
    "indicator_systems")
        echo "Pulling and running Indicator services..."
        docker pull $ECR_REGISTRY/tusta-ltp-service:latest
        docker pull $ECR_REGISTRY/tusta-strategy-preprocessor:latest
        docker pull $ECR_REGISTRY/tusta-strategy-evaluator:latest
        docker pull $ECR_REGISTRY/tusta-strategy-loader:latest
        docker pull $ECR_REGISTRY/tusta-market-data-service:latest
        docker run -d --name ltp-service --restart unless-stopped -p 8080:8080 $ECR_REGISTRY/tusta-ltp-service:latest
        docker run -d --name strategy-preprocessor --restart unless-stopped -p 8081:8080 $ECR_REGISTRY/tusta-strategy-preprocessor:latest
        docker run -d --name strategy-evaluator --restart unless-stopped -p 8082:8080 $ECR_REGISTRY/tusta-strategy-evaluator:latest
        docker run -d --name strategy-loader --restart unless-stopped -p 8083:8080 $ECR_REGISTRY/tusta-strategy-loader:latest
        docker run -d --name market-data-service --restart unless-stopped -p 8084:8080 $ECR_REGISTRY/tusta-market-data-service:latest
        ;;
    "system_monitering"|"tusta_ltp_2")
        echo "Pulling and running LTP services..."
        docker pull $ECR_REGISTRY/apt-ltp-main:latest
        docker pull $ECR_REGISTRY/apt-ltp-option-data:latest
        docker pull $ECR_REGISTRY/apt-ltp-websocket:latest
        # Main service runs on port 3000 for data processing
        docker run -d --name ltp-main --restart unless-stopped -p 8765:8765 $ECR_REGISTRY/apt-ltp-main:latest
        # Option data service runs on port 3001
        docker run -d --name ltp-option-data --restart unless-stopped -p 3001:3000 $ECR_REGISTRY/apt-ltp-option-data:latest
        # WebSocket server should run on port 8765 to serve WebSocket connections
        docker run -d --name apt-ltp-websocket --restart unless-stopped -p 3000:3000 $ECR_REGISTRY/apt-ltp-websocket:latest
        ;;
    "order_execution_1")
        echo "Pulling and running Order Execution services..."
        docker pull $ECR_REGISTRY/apt-websocket-manager:latest
        docker pull $ECR_REGISTRY/apt-position-update:latest
        docker pull $ECR_REGISTRY/apt-active-users:latest
        docker run -d --name apt-websocket-manager --restart unless-stopped -p 8080:8080 $ECR_REGISTRY/apt-websocket-manager:latest
        docker run -d --name position-update --restart unless-stopped -p 8081:8080 $ECR_REGISTRY/apt-position-update:latest
        docker run -d --name active-users --restart unless-stopped -p 8082:8080 $ECR_REGISTRY/apt-active-users:latest
        ;;
    # order_execution_2 - COMMENTED OUT DUE TO VCPU LIMIT
    # "order_execution_2")
    #     echo "Pulling and running Order Execution services..."
    #     docker pull $ECR_REGISTRY/apt-websocket-manager:latest
    #     docker pull $ECR_REGISTRY/apt-position-update:latest
    #     docker pull $ECR_REGISTRY/apt-active-users:latest
    #     docker run -d --name apt-websocket-manager --restart unless-stopped -p 8080:8080 $ECR_REGISTRY/apt-websocket-manager:latest
    #     docker run -d --name position-update --restart unless-stopped -p 8007:8007 $ECR_REGISTRY/apt-position-update:latest
    #     docker run -d --name active-users --restart unless-stopped -p 8082:8080 $ECR_REGISTRY/apt-active-users:latest
    #     ;;
    "position_manager")
        echo "Pulling and running Position Manager services..."
        docker pull $ECR_REGISTRY/position-maintenance-service:latest
        docker pull $ECR_REGISTRY/service2-webhook-strategies:latest
        docker pull $ECR_REGISTRY/service3-tg-sl-monitoring:latest
        docker run -d --name position-maintenance --restart unless-stopped  $ECR_REGISTRY/position-maintenance-service:latest
        docker run -d --name webhook-strategies --restart unless-stopped  $ECR_REGISTRY/service2-webhook-strategies:latest
        docker run -d --name tg-sl-monitoring --restart unless-stopped $ECR_REGISTRY/service3-tg-sl-monitoring:latest
        ;;
    *)
        echo "Unknown instance type: $instance_name"
        exit 1
        ;;
esac

# Show running containers
echo "Currently running containers:"
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo "=== Deployment completed for $instance_name ==="
DEPLOY_SCRIPT
    
    # Copy and execute the deployment script on the remote instance
    scp -i "$KEY_FILE" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        /tmp/deploy_${instance_name}.sh ec2-user@$instance_ip:/tmp/deploy.sh

    # Pre-copy any auxiliary scripts that the remote deploy script expects
    case "$instance_name" in
        "debezium")
            scp -i "$KEY_FILE" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
                "$ROOT_DIR/scripts/debezium.sh" ec2-user@$instance_ip:/tmp/debezium.sh
            scp -i "$KEY_FILE" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
                "$ROOT_DIR/scripts/debezium_robust.sh" ec2-user@$instance_ip:/tmp/debezium_robust.sh
            scp -i "$KEY_FILE" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
                "$ROOT_DIR/scripts/debezium_combined.sh" ec2-user@$instance_ip:/tmp/debezium_combined.sh
            ;;
        "tusta_backend_node")
            scp -i "$KEY_FILE" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
                "$ROOT_DIR/scripts/tusta_backend_node.sh" ec2-user@$instance_ip:/tmp/tusta_backend_node.sh
            ;;
    esac

    ssh -i "$KEY_FILE" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        -o ConnectTimeout=30 ec2-user@$instance_ip 'chmod +x /tmp/deploy.sh && /tmp/deploy.sh'
    
    if [ $? -eq 0 ]; then
        print_success "Successfully deployed to $instance_name"
        # Clean up temporary file
        rm -f /tmp/deploy_${instance_name}.sh
        return 0
    else
        print_error "Failed to deploy to $instance_name"
        # Clean up temporary file
        rm -f /tmp/deploy_${instance_name}.sh
        return 1
    fi
}

# Main deployment function
deploy_all() {
    print_status "Starting deployment of latest images to all EC2 instances..."
    
    check_prerequisites
    
    ECR_LOGIN=$(get_ecr_login)
    
    INSTANCES=$(get_instance_ips)
    
    if [ -z "$INSTANCES" ]; then
        print_error "No EC2 instances found or no IPs assigned"
        exit 1
    fi
    
    local total_instances=$(echo "$INSTANCES" | wc -l)
    print_status "Found $total_instances instances to deploy to"
    
    # Debug: Show all instances that will be deployed
    print_status "Instances to deploy:"
    echo "$INSTANCES" | while IFS='|' read -r name ip; do
        if [ -n "$name" ] && [ -n "$ip" ]; then
            print_status "  - $name ($ip)"
        fi
    done
    
    local failed_deployments=()
    local success_count=0
    
    # Process each instance
    set +e  # Temporarily disable exit on error
    
    # Convert INSTANCES to array to avoid subshell issues
    IFS=$'\n' read -d '' -r -a instance_array <<< "$INSTANCES"
    
    for instance_line in "${instance_array[@]}"; do
        if [ -n "$instance_line" ]; then
            IFS='|' read -r name ip <<< "$instance_line"
            if [ -n "$name" ] && [ -n "$ip" ]; then
                print_status "Processing instance: $name ($ip)"
                if deploy_to_instance "$name" "$ip" "$ECR_LOGIN"; then
                    success_count=$((success_count + 1))
                    print_success "Completed deployment to $name"
                else
                    failed_deployments+=("$name")
                    print_error "Failed deployment to $name"
                fi
            fi
        fi
    done
    
    set -e  # Re-enable exit on error
    
    print_status "Deployment completed!"
    print_success "Successfully deployed to $success_count instances"
    
    if [ ${#failed_deployments[@]} -gt 0 ]; then
        print_error "Failed deployments:"
        for instance in "${failed_deployments[@]}"; do
            print_error "  - $instance"
        done
        exit 1
    else
        print_success "All instances deployed successfully! 🎉"
    fi
}

# Show help
show_help() {
    cat <<EOF
Usage: $0 [OPTIONS]

Deploy latest Docker images to all EC2 instances.

OPTIONS:
    -h, --help          Show this help message
    -i, --instance NAME Deploy to specific instance only
    --status            Show status of all instances
    --dry-run           Show what would be deployed without executing

EXAMPLES:
    $0                  # Deploy to all instances
    $0 -i tusta_websocket  # Deploy to specific instance
    $0 --status         # Show instance status
    $0 --dry-run        # Show what would be deployed

REQUIREMENTS:
    - SSH key file: $KEY_FILE
    - AWS CLI configured
    - Terraform applied with EC2 instances running
    - Docker images pushed to ECR
    - jq installed for JSON parsing

NOTE: debezium and order_execution_2 instances are commented out due to vCPU limits

EOF
}

# Show instance status
show_status() {
    print_status "Getting status of all EC2 instances..."
    
    check_prerequisites
    INSTANCES=$(get_instance_ips)
    
    if [ -z "$INSTANCES" ]; then
        print_error "No EC2 instances found"
        exit 1
    fi
    
    echo "$INSTANCES" | while IFS='|' read -r name ip; do
        if [ -n "$name" ] && [ -n "$ip" ]; then
            print_status "Checking $name ($ip)..."
            if ssh -i "$KEY_FILE" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
                -o ConnectTimeout=10 "ec2-user@$ip" 'docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"' 2>/dev/null; then
                print_success "$name is accessible and running"
            else
                print_error "$name is not accessible or has issues"
            fi
            echo
        fi
    done
}

# Dry run mode
dry_run() {
    print_status "DRY RUN MODE - No actual deployment will occur"
    
    check_prerequisites
    INSTANCES=$(get_instance_ips)
    
    if [ -z "$INSTANCES" ]; then
        print_error "No EC2 instances found"
        exit 1
    fi
    
    echo "$INSTANCES" | while IFS='|' read -r name ip; do
        if [ -n "$name" ] && [ -n "$ip" ]; then
            print_status "Would deploy to: $name ($ip)"
        fi
    done
    
    print_success "Dry run completed - no changes made"
}

# Main script logic
main() {
    case "${1:-}" in
        -h|--help)
            show_help
            exit 0
            ;;
        --status)
            show_status
            exit 0
            ;;
        --dry-run)
            dry_run
            exit 0
            ;;
        -i|--instance)
            if [ -z "${2:-}" ]; then
                print_error "Instance name required with -i option"
                exit 1
            fi
            check_prerequisites
            ECR_LOGIN=$(get_ecr_login)
            INSTANCE_DATA=$(get_instance_ips | grep "^${2}|" || true)
            if [ -z "$INSTANCE_DATA" ]; then
                print_error "Instance '$2' not found"
                exit 1
            fi
            IFS='|' read -r name ip <<< "$INSTANCE_DATA"
            deploy_to_instance "$name" "$ip" "$ECR_LOGIN"
            ;;
        "")
            deploy_all
            ;;
        *)
            print_error "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
}

# Run main function
main "$@"