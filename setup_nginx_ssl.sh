#!/bin/bash
# setup_nginx_ssl.sh - Interactive Nginx and SSL setup script for backend node

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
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

print_prompt() {
    echo -e "${CYAN}[PROMPT]${NC} $1"
}

# Configuration
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
KEY_FILE="${ROOT_DIR}/test.pem"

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

# Function to get backend node IP
get_backend_node_ip() {
    print_status "Getting backend node IP from .env file..." 1>&2
    
    cd "$ROOT_DIR"
    
    ENV_FILE="${ROOT_DIR}/.env"
    
    if [ ! -f "$ENV_FILE" ]; then
        print_error ".env file not found. Please run update_env_with_ec2_ips.sh first to create/update the .env file"
        exit 1
    fi
    
    # Source the .env file to get the TUSTA_BACKEND_NODE_IP
    set -a  # automatically export all variables
    source "$ENV_FILE"
    set +a  # stop automatically exporting
    
    if [ -z "$TUSTA_BACKEND_NODE_IP" ]; then
        print_error "TUSTA_BACKEND_NODE_IP not found in .env file"
        print_error "Please run update_env_with_ec2_ips.sh to update the .env file with current IPs"
        exit 1
    fi
    
    # Print without trailing newline/whitespace to avoid SSH hostname issues
    printf "%s" "$TUSTA_BACKEND_NODE_IP"
}

# Function to get user input
get_user_input() {
    echo
    print_prompt "Please provide the following information for Nginx and SSL setup:"
    echo
    
    # Domain name
    while true; do
        read -p "$(print_prompt "Enter your domain name (e.g., api.atoms.trade): ")" DOMAIN_NAME
        if [[ -n "$DOMAIN_NAME" ]]; then
            break
        else
            print_error "Domain name cannot be empty. Please try again."
        fi
    done

    # Update Domain_Name in .env file
    print_status "Updating Domain_Name in .env file..."
    if [ -f "$ROOT_DIR/.env" ]; then
        # Remove existing Domain_Name line if it exists and add new one
        sed -i.bak '/^Domain_Name/d' "$ROOT_DIR/.env"
        echo "Domain_Name=$DOMAIN_NAME" >> "$ROOT_DIR/.env"
        rm -f "$ROOT_DIR/.env.bak"
        print_success "Updated Domain_Name in .env file"
    else
        print_warning "Could not find .env file to update Domain_Name"
    fi
    
    # WebSocket Elastic IP
    while true; do
        read -p "$(print_prompt "Enter WebSocket service Elastic IP (e.g., 13.201.244.155): ")" WS_ELASTIC_IP
        if [[ "$WS_ELASTIC_IP" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
            break
        else
            print_error "Invalid IP address format. Please enter a valid IP address."
        fi
    done
    
    # PostgreSQL Listener Elastic IP
    while true; do
        read -p "$(print_prompt "Enter PostgreSQL Listener Elastic IP (e.g., 65.1.215.184): ")" PG_ELASTIC_IP
        if [[ "$PG_ELASTIC_IP" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
            break
        else
            print_error "Invalid IP address format. Please enter a valid IP address."
        fi
    done
    
    # Email for SSL certificate
    while true; do
        read -p "$(print_prompt "Enter email address for SSL certificate (e.g., admin@atoms.trade): ")" EMAIL_ADDRESS
        if [[ "$EMAIL_ADDRESS" =~ ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$ ]]; then
            break
        else
            print_error "Invalid email format. Please enter a valid email address."
        fi
    done
    
    # Chart service port (optional)
    read -p "$(print_prompt "Enter chart service port (default: 5000): ")" CHART_PORT
    CHART_PORT=${CHART_PORT:-5000}
    
    echo
    print_status "Configuration Summary:"
    echo "  Domain Name: $DOMAIN_NAME"
    echo "  WebSocket IP: $WS_ELASTIC_IP"
    echo "  PostgreSQL Listener IP: $PG_ELASTIC_IP"
    echo "  Email: $EMAIL_ADDRESS"
    echo "  Chart Port: $CHART_PORT"
    echo
    
    read -p "$(print_prompt "Do you want to proceed with this configuration? (y/N): ")" CONFIRM
    if [[ ! "$CONFIRM" =~ ^[Yy]$ ]]; then
        print_warning "Setup cancelled by user."
        exit 0
    fi
}

# Function to create Nginx configuration
create_nginx_config() {
    local domain="$1"
    local ws_ip="$2"
    local pg_ip="$3"
    local chart_port="$4"
    
    print_status "Creating Nginx configuration..."
    
    cat > /tmp/nginx_backend.conf << EOF
server {
    listen 80;
    server_name $domain;

    # Chart service
    location /v2/chart {
        proxy_pass http://127.0.0.1:$chart_port;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }

    # Main backend service
    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_cache_bypass \$http_upgrade;
    }

    # WebSocket service
    location /ws {
       proxy_pass http://$ws_ip:3000;
       proxy_http_version 1.1;
       proxy_set_header Upgrade \$http_upgrade;
       proxy_set_header Connection "Upgrade";
       proxy_set_header Host \$host;
       proxy_set_header X-Real-IP \$remote_addr;
       proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
       proxy_set_header X-Forwarded-Proto \$scheme;

       proxy_read_timeout 3600s;
       proxy_send_timeout 3600s;
       keepalive_timeout 3600s;
       send_timeout 3600s;
       proxy_buffering off;
    }

    # PostgreSQL listener service
    location /postgres-listener {
        proxy_pass http://$pg_ip:8080/;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "Upgrade";
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;

        proxy_read_timeout 3600s;
        proxy_send_timeout 3600s;
        keepalive_timeout 3600s;
        send_timeout 3600s;
        proxy_buffering off;
    }
}
EOF
}

# Function to setup Nginx and SSL on remote server
setup_nginx_ssl_remote() {
    local backend_ip="$1"
    local domain="$2"
    local email="$3"
    
    # Sanitize backend_ip to remove any whitespace/newlines
    backend_ip=$(echo "$backend_ip" | tr -d ' \t\r\n')

    print_status "Setting up Nginx and SSL on backend node ($backend_ip)..."
    
    # Create the setup script for remote execution
    cat > /tmp/nginx_ssl_setup.sh << 'REMOTE_SCRIPT'
#!/bin/bash
set -euo pipefail

echo "=== Starting Nginx and SSL setup on Amazon Linux 2023 ==="

detect_pkg_manager() {
  if command -v dnf >/dev/null 2>&1; then
    echo dnf
  elif command -v yum >/dev/null 2>&1; then
    echo yum
  elif command -v apt-get >/dev/null 2>&1; then
    echo apt
  else
    echo unknown
  fi
}

PKG_MGR=$(detect_pkg_manager)
echo "Detected package manager: $PKG_MGR"

case "$PKG_MGR" in
  dnf)
    echo "Updating system packages..."
    sudo dnf update -y
    echo "Installing Nginx..."
    sudo dnf install -y nginx
    echo "Installing Certbot..."
    # Prefer distro certbot if available; fallback to pip
    if sudo dnf install -y certbot python3-certbot-nginx; then
      true
    else
      sudo dnf install -y python3-pip
      sudo pip3 install certbot certbot-nginx
      # Pin libraries compatible with older OpenSSL on AL2-like systems
      sudo pip3 install 'urllib3<2' 'requests<2.29' || true
      sudo ln -sf /usr/local/bin/certbot /usr/bin/certbot
    fi
    ;;
  yum)
    echo "Updating system packages..."
    sudo yum update -y
    echo "Installing Nginx..."
    sudo yum install -y nginx
    echo "Installing Certbot..."
    # Enable extras/epel for Amazon Linux 2
    if command -v amazon-linux-extras >/dev/null 2>&1; then
      sudo amazon-linux-extras enable -y epel || true
    fi
    # Try distro packages first
    if sudo yum install -y certbot python3-certbot-nginx; then
      true
    else
      sudo yum install -y python3-pip || true
      sudo pip3 install certbot certbot-nginx
      # Pin libraries compatible with OpenSSL 1.0.2 on AL2
      sudo pip3 install 'urllib3<2' 'requests<2.29' || true
      sudo ln -sf /usr/local/bin/certbot /usr/bin/certbot
    fi
    ;;
  apt)
    echo "Updating system packages..."
    sudo apt-get update -y
    echo "Installing Nginx..."
    sudo apt-get install -y nginx
    echo "Installing Certbot..."
    sudo apt-get install -y certbot python3-certbot-nginx
    ;;
  *)
    echo "Unsupported system: no known package manager found" >&2
    exit 1
    ;;
esac

# Start and enable Nginx
echo "Starting Nginx service..."
sudo systemctl enable nginx || true
sudo systemctl restart nginx || sudo systemctl start nginx

# Copy Nginx configuration
echo "Configuring Nginx..."
sudo mkdir -p /etc/nginx/conf.d
sudo cp /tmp/nginx_backend.conf /etc/nginx/conf.d/backend.conf

# Test Nginx configuration
echo "Testing Nginx configuration..."
sudo nginx -t

# Reload Nginx
echo "Reloading Nginx..."
sudo systemctl reload nginx || sudo systemctl restart nginx

# Obtain SSL certificate
echo "Obtaining SSL certificate for $DOMAIN_NAME..."
if ! command -v certbot >/dev/null 2>&1; then
  echo "certbot not found on PATH" >&2
  exit 1
fi
sudo certbot --nginx -d "$DOMAIN_NAME" --non-interactive --agree-tos -m "$EMAIL_ADDRESS"

# Setup auto-renewal
echo "Setting up SSL certificate auto-renewal..."
if command -v crontab >/dev/null 2>&1; then
  # use system crontab to avoid user-specific environments
  echo "0 3 * * * root /usr/bin/certbot renew --quiet" | sudo tee /etc/cron.d/certbot-renew >/dev/null
  sudo chmod 644 /etc/cron.d/certbot-renew
else
  echo "0 3 * * * root /usr/bin/certbot renew --quiet" | sudo tee -a /etc/crontab >/dev/null
fi

# Test SSL certificate
echo "Testing SSL certificate..."
sudo certbot certificates || true

echo "=== Nginx and SSL setup completed successfully! ==="
echo "Your domain $DOMAIN_NAME is now accessible via HTTPS"
REMOTE_SCRIPT

    # Copy files to remote server (stdin over SSH to avoid non-interactive shell output issues)
    print_status "Copying configuration files to backend node..."
    ssh -i "$KEY_FILE" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        ec2-user@$backend_ip "cat > /tmp/nginx_backend.conf" < /tmp/nginx_backend.conf
    
    ssh -i "$KEY_FILE" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        ec2-user@$backend_ip "cat > /tmp/nginx_ssl_setup.sh" < /tmp/nginx_ssl_setup.sh
    
    # Execute setup script on remote server
    print_status "Executing Nginx and SSL setup on backend node..."
    ssh -i "$KEY_FILE" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        -o ConnectTimeout=30 ec2-user@$backend_ip \
        "chmod +x /tmp/nginx_ssl_setup.sh && DOMAIN_NAME='$domain' EMAIL_ADDRESS='$email' /tmp/nginx_ssl_setup.sh"
    
    if [ $? -eq 0 ]; then
        print_success "Nginx and SSL setup completed successfully!"
        print_success "Your domain $domain is now accessible via HTTPS"
    else
        print_error "Nginx and SSL setup failed!"
        exit 1
    fi
}

# Function to verify setup
verify_setup() {
    local domain="$1"
    
    print_status "Verifying setup..."
    
    # Test HTTP redirect
    print_status "Testing HTTP to HTTPS redirect..."
    if curl -s -I "http://$domain" | grep -q "301\|302"; then
        print_success "HTTP to HTTPS redirect is working"
    else
        print_warning "HTTP to HTTPS redirect may not be working"
    fi
    
    # Test HTTPS
    print_status "Testing HTTPS connection..."
    if curl -s -I "https://$domain" | grep -q "200 OK"; then
        print_success "HTTPS connection is working"
    else
        print_warning "HTTPS connection may not be working"
    fi
    
    # Test SSL certificate
    print_status "Testing SSL certificate..."
    if echo | openssl s_client -servername $domain -connect $domain:443 2>/dev/null | openssl x509 -noout -dates; then
        print_success "SSL certificate is valid"
    else
        print_warning "SSL certificate validation failed"
    fi
}

# Main function
main() {
    print_status "🚀 Starting Nginx and SSL setup for TUSTA Backend Node"
    echo
    
    # Check prerequisites
    check_prerequisites
    
    # Get backend node IP
    BACKEND_IP=$(get_backend_node_ip)
    print_success "Found backend node at: $BACKEND_IP"
    
    # Get user input
    get_user_input
    
    # Create Nginx configuration
    create_nginx_config "$DOMAIN_NAME" "$WS_ELASTIC_IP" "$PG_ELASTIC_IP" "$CHART_PORT"
    
    # Setup Nginx and SSL on remote server
    setup_nginx_ssl_remote "$BACKEND_IP" "$DOMAIN_NAME" "$EMAIL_ADDRESS"
    
    # Verify setup
    verify_setup "$DOMAIN_NAME"
    
    # Cleanup
    rm -f /tmp/nginx_backend.conf /tmp/nginx_ssl_setup.sh
    
    print_success "🎉 Nginx and SSL setup completed successfully!"
    echo
    print_status "Next steps:"
    echo "  1. Update your DNS records to point $DOMAIN_NAME to $BACKEND_IP"
    echo "  2. Test your domain: https://$DOMAIN_NAME"
    echo "  3. Monitor SSL certificate renewal: sudo certbot certificates"
    echo
}

# Show help
show_help() {
    cat <<EOF
Usage: $0 [OPTIONS]

Interactive Nginx and SSL setup script for TUSTA Backend Node.

This script will:
  1. Read backend node IP from .env file
  2. SSH into the backend node EC2 instance
  3. Prompt for domain name, Elastic IPs, and email
  4. Install and configure Nginx
  5. Obtain SSL certificate from Let's Encrypt
  6. Configure auto-renewal

OPTIONS:
    -h, --help          Show this help message

REQUIREMENTS:
    - SSH key file: $KEY_FILE
    - .env file with TUSTA_BACKEND_NODE_IP (run update_env_with_ec2_ips.sh first)
    - Backend node must be running and accessible

EXAMPLES:
    $0                  # Run interactive setup
    $0 --help           # Show this help

EOF
}

# Handle command line arguments
case "${1:-}" in
    -h|--help)
        show_help
        exit 0
        ;;
    "")
        main
        ;;
    *)
        print_error "Unknown option: $1"
        show_help
        exit 1
        ;;
esac
