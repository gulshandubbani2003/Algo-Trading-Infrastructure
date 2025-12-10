#!/usr/bin/env bash
set -e

# Detect actual user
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
echo "📦 Installing essential build tools & system packages..."
sudo dnf install -y --allowerasing \
    docker \
    git \
    curl \
    wget \
    unzip \
    jq \
    postgresql \
    python3 \
    python3-pip \
    tar \
    gzip \
    gcc \
    gcc-c++ \
    make \
    python3-devel

# --- Install NodeJS + npm ---
echo "📦 Installing Node.js + npm..."
sudo dnf install -y nodejs npm

echo "NodeJS version: $(node --version)"
echo "NPM version: $(npm --version)"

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
    echo "✅ Terraform already installed"
fi

# --- Install AWS CLI v2 ---
echo "☁️ Installing AWS CLI v2..."
if ! command -v aws >/dev/null 2>&1; then
    cd /tmp
    curl "https://awscli.amazonaws.com/awscli-exe-linux-aarch64.zip" -o "awscliv2.zip"
    unzip -o awscliv2.zip
    sudo ./aws/install
    rm -rf aws awscliv2.zip
    cd -
    echo "✅ AWS CLI v2 installed"
else
    echo "✅ AWS CLI already installed"
fi

# --- Setup pipx and pyarmor ---
echo "📦 Installing pipx and pyarmor..."
python3 -m pip install --user pipx
export PATH="$ACTUAL_HOME/.local/bin:$PATH"

pipx install pyarmor || python3 -m pip install --user pyarmor

echo "pyarmor version:"
pyarmor --version || echo "⚠️ pyarmor failed but continuing..."

# --- Clone or update repository ---
echo "📥 Setting up repository..."
if [ ! -d "$ACTUAL_HOME/clinet-deploy" ]; then
    cd "$ACTUAL_HOME"
    git clone https://github.com/keyuar21/clinet-deploy.git
    sudo chown -R "$ACTUAL_USER:$ACTUAL_USER" clinet-deploy
    echo "✅ Repository cloned"
else
    cd "$ACTUAL_HOME/clinet-deploy"
    git pull --rebase
    echo "✅ Repository updated"
fi

# --- Fix permissions ---
sudo chown -R "$ACTUAL_USER:$ACTUAL_USER" "$ACTUAL_HOME/clinet-deploy"
find "$ACTUAL_HOME/clinet-deploy" -type f -name "*.sh" -exec chmod +x {} +

# --- Verify ---
echo "=========================================="
echo "🔍 Verifying installations..."
echo "Docker: $(docker --version)"
docker-compose --version 2>/dev/null || docker compose version
git --version
terraform version | head -n1
aws --version
jq --version
psql --version
python3 --version
pip3 --version
node --version
npm --version
echo "pyarmor: $(pyarmor --version || echo 'not found')"
echo "=========================================="
echo "🎉 Setup complete"
echo "Run: newgrp docker"
echo "cd ~/clinet-deploy"
echo "sudo ./complete_deploy.sh"
echo "=========================================="
