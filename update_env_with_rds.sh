#!/bin/bash
set -euo pipefail

# Script to update .env file with RDS endpoint from Terraform output

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="${ROOT_DIR}/.env"

echo "🔧 Updating .env file with RDS endpoint from Terraform..."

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
EOF
    echo "✅ .env file created"
    # If GH_PAT_TOKEN is already exported in the environment, persist it into the new .env
    if [ -n "${GH_PAT_TOKEN:-}" ]; then
        sed -i.bak "s|^GH_PAT_TOKEN=.*|GH_PAT_TOKEN=${GH_PAT_TOKEN}|" "$ENV_FILE" || true
        rm -f "${ENV_FILE}.bak"
    fi
fi

# Get RDS endpoint from Terraform output
echo "🔍 Getting RDS endpoint from Terraform..."
RDS_ENDPOINT=$(terraform output -raw rds_endpoint 2>/dev/null || echo "")

if [ -z "$RDS_ENDPOINT" ] || [ "$RDS_ENDPOINT" = "null" ]; then
    echo "❌ RDS endpoint not found in Terraform output"
    echo "   Make sure Terraform has been applied and RDS is enabled"
    exit 1
fi

echo "✅ RDS endpoint found: $RDS_ENDPOINT"

# Extract hostname from endpoint (remove port if present)
RDS_HOST=$(echo "$RDS_ENDPOINT" | cut -d: -f1)

echo "🏠 RDS hostname: $RDS_HOST"

# Update .env file with RDS endpoint
echo "📝 Updating .env file with RDS endpoint..."

# Create backup of current .env file
cp "$ENV_FILE" "${ENV_FILE}.backup.$(date +%Y%m%d_%H%M%S)"

# Update PG_HOST in .env file
if grep -q "^PG_HOST=" "$ENV_FILE"; then
    # Replace existing PG_HOST
    sed -i.bak "s|^PG_HOST=.*|PG_HOST=$RDS_HOST|" "$ENV_FILE"
    rm -f "${ENV_FILE}.bak"
else
    # Add PG_HOST if it doesn't exist
    echo "PG_HOST=$RDS_HOST" >> "$ENV_FILE"
fi

# Also update DB_HOST if it exists
if grep -q "^DB_HOST=" "$ENV_FILE"; then
    sed -i.bak "s|^DB_HOST=.*|DB_HOST=$RDS_HOST|" "$ENV_FILE"
    rm -f "${ENV_FILE}.bak"
fi

echo "✅ .env file updated successfully!"
echo "   PG_HOST=$RDS_HOST"

# Display updated .env file
echo ""
echo "📋 Updated .env file contents:"
echo "================================"
cat "$ENV_FILE"
echo "================================"
