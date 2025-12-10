#!/bin/bash
set -euo pipefail

# Script to update .env file with EC2 IPs from Terraform output
# First tries Elastic IP, then falls back to Public IP if EIP not available

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="${ROOT_DIR}/.env"

echo "🌐 Updating .env file with EC2 IPs from Terraform..."

# Check if .env file exists, create if not
if [ ! -f "$ENV_FILE" ]; then
    echo "📝 Creating .env file..."
    cat > "$ENV_FILE" << 'EOF'
# Database Configuration
PG_HOST=
PG_PORT=5432
PG_DB=postgres
PG_USER=postgres
PG_PASSWORD=Admin_1

# AWS Configuration
AWS_ACCOUNT_ID=${AWS_ACCOUNT_ID}
USER_AWS_ACCOUNT_ID=${AWS_ACCOUNT_ID}

# GitHub Configuration
GH_PAT_TOKEN=

# EC2 Instance IPs (Elastic IP preferred, Public IP as fallback)
# Note: order_execution_2 is commented out due to vCPU limits
TUSTA_WEBSOCKET_IP=
DEBEZIUM_IP=
TUSTA_BACKEND_NODE_IP=
INDICATOR_SYSTEMS_IP=
SYSTEM_MONITERING_IP=
TUSTA_LTP_2_IP=
ORDER_EXECUTION_1_IP=
# ORDER_EXECUTION_2_IP=  # COMMENTED OUT DUE TO VCPU LIMIT
POSITION_MANAGER_IP=
EOF
    # If GH_PAT_TOKEN is already exported in the environment, persist it into the new .env
    if [ -n "${GH_PAT_TOKEN:-}" ]; then
        sed -i.bak "s|^GH_PAT_TOKEN=.*|GH_PAT_TOKEN=${GH_PAT_TOKEN}|" "$ENV_FILE" || true
        rm -f "${ENV_FILE}.bak"
    fi
    echo "✅ .env file created"
fi

# Get EC2 instances data from Terraform output
echo "🔍 Getting EC2 instance IPs from Terraform..."
EC2_DATA=$(terraform output -json ec2_instances 2>/dev/null || echo "{}")

if [ "$EC2_DATA" = "{}" ] || [ -z "$EC2_DATA" ]; then
    echo "❌ EC2 instances data not found in Terraform output"
    echo "   Make sure Terraform has been applied and EC2 instances are created"
    exit 1
fi

echo "✅ EC2 instances data found"

# Function to get IP (Elastic IP first, then Public IP as fallback)
get_instance_ip() {
    local instance_name="$1"
    local elastic_ip=$(echo "$EC2_DATA" | jq -r ".${instance_name}.elastic_ip // empty")
    local public_ip=$(echo "$EC2_DATA" | jq -r ".${instance_name}.public_ip // empty")
    
    if [ -n "$elastic_ip" ] && [ "$elastic_ip" != "null" ]; then
        echo "$elastic_ip"
    elif [ -n "$public_ip" ] && [ "$public_ip" != "null" ]; then
        echo "$public_ip"
    else
        echo ""
    fi
}

# Extract IPs using the fallback function (excluding commented out instances)
TUSTA_WEBSOCKET_IP=$(get_instance_ip "tusta_websocket")
DEBEZIUM_IP=$(get_instance_ip "debezium")
TUSTA_BACKEND_NODE_IP=$(get_instance_ip "tusta_backend_node")
INDICATOR_SYSTEMS_IP=$(get_instance_ip "indicator_systems")
SYSTEM_MONITERING_IP=$(get_instance_ip "system_monitering")
TUSTA_LTP_2_IP=$(get_instance_ip "tusta_ltp_2")
ORDER_EXECUTION_1_IP=$(get_instance_ip "order_execution_1")
# ORDER_EXECUTION_2_IP=$(get_instance_ip "order_execution_2")  # COMMENTED OUT DUE TO VCPU LIMIT
POSITION_MANAGER_IP=$(get_instance_ip "position_manager")

# Create backup of current .env file
cp "$ENV_FILE" "${ENV_FILE}.backup.$(date +%Y%m%d_%H%M%S)"

echo "📝 Updating .env file with EC2 IPs..."

# Function to update or add a variable in .env file
update_env_var() {
    local var_name="$1"
    local var_value="$2"
    
    if [ -n "$var_value" ] && [ "$var_value" != "null" ]; then
        if grep -q "^${var_name}=" "$ENV_FILE"; then
            # Replace existing variable
            sed -i.bak "s|^${var_name}=.*|${var_name}=$var_value|" "$ENV_FILE"
        else
            # Add variable if it doesn't exist
            echo "${var_name}=$var_value" >> "$ENV_FILE"
        fi
    fi
}

# Update all EC2 IPs (excluding commented out instances)
update_env_var "TUSTA_WEBSOCKET_IP" "$TUSTA_WEBSOCKET_IP"
update_env_var "DEBEZIUM_IP" "$DEBEZIUM_IP"
update_env_var "TUSTA_BACKEND_NODE_IP" "$TUSTA_BACKEND_NODE_IP"
update_env_var "INDICATOR_SYSTEMS_IP" "$INDICATOR_SYSTEMS_IP"
update_env_var "SYSTEM_MONITERING_IP" "$SYSTEM_MONITERING_IP"
update_env_var "TUSTA_LTP_2_IP" "$TUSTA_LTP_2_IP"
update_env_var "ORDER_EXECUTION_1_IP" "$ORDER_EXECUTION_1_IP"
# update_env_var "ORDER_EXECUTION_2_IP" "$ORDER_EXECUTION_2_IP"  # COMMENTED OUT DUE TO VCPU LIMIT
update_env_var "POSITION_MANAGER_IP" "$POSITION_MANAGER_IP"

# Clean up backup files
rm -f "${ENV_FILE}.bak"

echo "✅ .env file updated successfully with EC2 IPs!"

# Display the updated EC2 IPs
echo ""
echo "🌐 EC2 Instance IPs (Elastic IP preferred, Public IP as fallback):"
echo "================================"
echo "TUSTA_WEBSOCKET_IP=$TUSTA_WEBSOCKET_IP"
echo "DEBEZIUM_IP=$DEBEZIUM_IP"
echo "TUSTA_BACKEND_NODE_IP=$TUSTA_BACKEND_NODE_IP"
echo "INDICATOR_SYSTEMS_IP=$INDICATOR_SYSTEMS_IP"
echo "SYSTEM_MONITERING_IP=$SYSTEM_MONITERING_IP"
echo "TUSTA_LTP_2_IP=$TUSTA_LTP_2_IP"
echo "ORDER_EXECUTION_1_IP=$ORDER_EXECUTION_1_IP"
echo "ORDER_EXECUTION_2_IP=COMMENTED OUT (vCPU limit)"
echo "POSITION_MANAGER_IP=$POSITION_MANAGER_IP"
echo "================================"

# Display updated .env file
echo ""
echo "📋 Updated .env file contents:"
echo "================================"
cat "$ENV_FILE"
echo "================================"
