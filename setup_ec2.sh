#!/usr/bin/env bash
set -e

# Detect the actual user (works even when run with sudo)
if [ -n "$SUDO_USER" ]; then
    ACTUAL_USER="$SUDO_USER"
    ACTUAL_HOME=$(eval echo ~"$SUDO_USER")
else
    ACTUAL_USER="$USER"
    ACTUAL_HOME="$HOME"
fi

echo "=========================================="
echo "EC2 Setup Script for clinet-deploy"
echo "Running as: $(whoami)"
echo "Actual user: $ACTUAL_USER"
echo "=========================================="

# --- Update system ---
echo "📦 Updating system packages..."
sudo dnf update -y

# --- Install essential tools ---
echo "📦 Installing essential tools..."
sudo dnf install -y --allowerasing \
    docker \
    git \
    curl \
    wget \
    unzip \
    jq \
    postgresql17 \
    python3 \
    tar \
    gzip

# --- Install Docker Compose ---
echo "🐳 Installing Docker Compose..."
if ! command -v docker-compose >/dev/null 2>&1 && ! docker compose version >/dev/null 2>&1; then
    sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-linux-aarch64" \
        -o /usr/local/bin/docker-compose
    sudo chmod +x /usr/local/bin/docker-compose
    echo "✅ Docker Compose installed"
else
    echo "✅ Docker Compose already installed"
fi

# --- Setup Docker ---
echo "🐳 Setting up Docker..."
sudo systemctl enable --now docker
sudo usermod -aG docker "$ACTUAL_USER" || true

# --- Install Terraform ---
echo "🏗️  Installing Terraform..."
if ! command -v terraform >/dev/null 2>&1; then
    TERRAFORM_VERSION="1.13.5"
    ARCH="arm64"
    cd /tmp
    curl -L -o terraform.zip "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_${ARCH}.zip"
    unzip -o terraform.zip
    sudo mv terraform /usr/local/bin/
    rm -f terraform.zip
    cd -
    echo "✅ Terraform ${TERRAFORM_VERSION} installed"
else
    echo "✅ Terraform already installed: $(terraform version | head -n1)"
fi

# --- Install AWS CLI v2 ---
echo "☁️  Installing AWS CLI v2..."
if ! command -v aws >/dev/null 2>&1; then
    cd /tmp
    curl "https://awscli.amazonaws.com/awscli-exe-linux-aarch64.zip" -o "awscliv2.zip"
    unzip -o awscliv2.zip
    sudo ./aws/install
    rm -rf aws awscliv2.zip
    cd -
    echo "✅ AWS CLI v2 installed"
else
    echo "✅ AWS CLI already installed: $(aws --version)"
fi

# --- Setup Python and pip ---
echo "🐍 Setting up Python and pip..."
if ! python3 -m pip --version >/dev/null 2>&1; then
    # Try ensurepip first
    python3 -m ensurepip --upgrade --user 2>/dev/null || \
    python3 -m ensurepip --user 2>/dev/null || \
    (curl -sSL https://bootstrap.pypa.io/get-pip.py | python3 - --user)
fi

# --- Install pipx and pyarmor ---
echo "📦 Installing pipx and pyarmor..."
python3 -m pip install --user pipx

# Ensure pipx path is set for the actual user
PIPX_BIN_PATH="$ACTUAL_HOME/.local/bin"
if [ -d "$PIPX_BIN_PATH" ]; then
    # Add to PATH for current session
    export PATH="$PIPX_BIN_PATH:$PATH"
    
    # Add to user's shell profile for persistence
    if [ -f "$ACTUAL_HOME/.bashrc" ]; then
        if ! grep -q "$PIPX_BIN_PATH" "$ACTUAL_HOME/.bashrc" 2>/dev/null; then
            echo "" >> "$ACTUAL_HOME/.bashrc"
            echo "# Added by setup_ec2.sh" >> "$ACTUAL_HOME/.bashrc"
            echo "export PATH=\"\$HOME/.local/bin:\$PATH\"" >> "$ACTUAL_HOME/.bashrc"
        fi
    fi
    
    if [ -f "$ACTUAL_HOME/.bash_profile" ]; then
        if ! grep -q "$PIPX_BIN_PATH" "$ACTUAL_HOME/.bash_profile" 2>/dev/null; then
            echo "" >> "$ACTUAL_HOME/.bash_profile"
            echo "# Added by setup_ec2.sh" >> "$ACTUAL_HOME/.bash_profile"
            echo "export PATH=\"\$HOME/.local/bin:\$PATH\"" >> "$ACTUAL_HOME/.bash_profile"
        fi
    fi
fi

# Install pyarmor via pipx
"$PIPX_BIN_PATH/pipx" ensurepath || true
"$PIPX_BIN_PATH/pipx" install pyarmor || python3 -m pip install --user pyarmor

# Verify pyarmor installation
if "$PIPX_BIN_PATH/pyarmor" --version >/dev/null 2>&1 || pyarmor --version >/dev/null 2>&1; then
    echo "✅ pyarmor installed"
else
    echo "⚠️  Warning: pyarmor verification failed, but continuing..."
fi

# --- Clone or update repository ---
echo "📥 Setting up repository..."
if [ ! -d "$ACTUAL_HOME/clinet-deploy" ]; then
    cd "$ACTUAL_HOME"
    # Clone repository - use GITHUB_TOKEN if provided, otherwise use public URL
    if [ -n "${GITHUB_TOKEN:-}" ]; then
        git clone "https://${GITHUB_TOKEN}@github.com/keyuar21/clinet-deploy.git"
    else
        git clone "https://github.com/keyuar21/clinet-deploy.git"
    fi
    sudo chown -R "$ACTUAL_USER:$ACTUAL_USER" clinet-deploy
    echo "✅ Repository cloned"
else
    cd "$ACTUAL_HOME/clinet-deploy"
    sudo -u "$ACTUAL_USER" git pull || git pull
    echo "✅ Repository updated"
fi

# --- Fix permissions ---
echo "🔐 Setting up permissions..."
if [ -d "$ACTUAL_HOME/clinet-deploy" ]; then
    sudo chown -R "$ACTUAL_USER:$ACTUAL_USER" "$ACTUAL_HOME/clinet-deploy"
    # Make scripts executable
    find "$ACTUAL_HOME/clinet-deploy" -type f -name "*.sh" -exec chmod +x {} + || true
fi

# --- Verify installations ---
echo ""
echo "=========================================="
echo "✅ Setup Complete! Verifying installations..."
echo "=========================================="

echo -n "Docker: "
docker --version || echo "❌ Not found"

echo -n "Docker Compose: "
docker-compose --version 2>/dev/null || docker compose version 2>/dev/null || echo "❌ Not found"

echo -n "Git: "
git --version || echo "❌ Not found"

echo -n "Terraform: "
terraform version | head -n1 || echo "❌ Not found"

echo -n "AWS CLI: "
aws --version || echo "❌ Not found"

echo -n "jq: "
jq --version || echo "❌ Not found"

echo -n "PostgreSQL Client: "
psql --version || echo "❌ Not found"

echo -n "Python3: "
python3 --version || echo "❌ Not found"

echo -n "pip: "
python3 -m pip --version || echo "❌ Not found"

echo ""
echo "=========================================="
echo "✅ Setup complete!"
echo "=========================================="
echo ""
echo "Next steps:"
echo "  1. Log out and log back in (or run: newgrp docker)"
echo "  2. cd ~/clinet-deploy"
echo "  3. sudo ./complete_deploy.sh"
echo ""
echo "Note: You may need to configure AWS credentials:"
echo "  aws configure"
echo ""