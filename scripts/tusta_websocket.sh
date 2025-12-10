#!/bin/bash
# EC2 User Data Script for running multiple Docker containers from ECR

# Set up logging to see output in the system log
exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1

echo "Starting user data script execution at $(date)"

# Wait for network connectivity and NAT Gateway to be ready
echo "Waiting for network connectivity..."
for i in {1..30}; do
    if ping -c 1 -W 2 8.8.8.8 &>/dev/null || curl -s --max-time 3 https://aws.amazon.com &>/dev/null; then
        echo "Network connectivity confirmed"
        break
    fi
    echo "Waiting for network... ($i/30)"
    sleep 2
done

# Configure yum to handle repository timeouts gracefully
echo "Configuring yum repositories..."
sudo yum-config-manager --save --setopt=*.skip_if_unavailable=true || true
sudo yum-config-manager --save --setopt=*.timeout=30 || true

# Retry function for yum commands
retry_yum() {
    local cmd="$1"
    local max_attempts=5
    local attempt=1
    while [ $attempt -le $max_attempts ]; do
        echo "Attempt $attempt of $max_attempts: $cmd"
        if eval "sudo yum $cmd --skip-broken" 2>&1; then
            return 0
        fi
        if [ $attempt -lt $max_attempts ]; then
            local wait_time=$((attempt * 3))
            echo "Retrying in ${wait_time} seconds..."
            sleep ${wait_time}
        fi
        attempt=$((attempt + 1))
    done
    echo "Warning: Command failed after $max_attempts attempts, continuing anyway..."
    return 0
}

# 1. Update packages and install Docker
echo "Updating packages..."
retry_yum "update -y"

echo "Enabling Docker extra..."
sudo amazon-linux-extras enable docker || echo "Docker extra already enabled or failed, continuing..."

echo "Installing Docker..."
retry_yum "install -y docker"

# Verify Docker installation
if ! command -v docker &>/dev/null; then
    echo "ERROR: Docker was not installed successfully!"
    echo "Attempting to check if docker package exists..."
    sudo yum list installed docker || echo "Docker package not found in installed packages"
    exit 1
fi

echo "Docker installed successfully. Starting Docker service..."
sudo systemctl start docker
sudo systemctl enable docker
sudo usermod -a -G docker ec2-user
chkconfig docker on

# Verify Docker is running
if ! sudo systemctl is-active --quiet docker; then
    echo "ERROR: Docker service failed to start!"
    sudo systemctl status docker
    exit 1
fi
echo "Docker service is running successfully."

# 2. Define ECR info
AWS_REGION="ap-south-1"
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

# Image URIs
ECR_IMAGE_WS="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/apt-websocket-manager:latest"
ECR_IMAGE_MAIN="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/apt-websocket-server:latest"

# 3. Log in to Amazon ECR
echo "Logging in to ECR..."
aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com

if [ $? -ne 0 ]; then
    echo "ECR login failed!"
    exit 1
fi
echo "ECR login successful."

# 4. Pull Docker images
echo "Pulling WebSocket Manager image: ${ECR_IMAGE_WS}"
docker pull ${ECR_IMAGE_WS} || { echo "Failed to pull WebSocket Manager image"; exit 1; }

echo "Pulling WebSocket Server image: ${ECR_IMAGE_MAIN}"
docker pull ${ECR_IMAGE_MAIN} || { echo "Failed to pull WebSocket Server image"; exit 1; }

# 5. Run Docker containers
# Adjust ports as per your app requirements
echo "Running WebSocket Manager container..."
docker run -d -p 3001:3000 --name websocket-manager --restart=always ${ECR_IMAGE_WS} || { echo "Failed to run WebSocket Manager container"; exit 1; }

echo "Running WebSocket Server container..."
docker run -d -p 3000:3000 --name websocket-server --restart=always ${ECR_IMAGE_MAIN} || { echo "Failed to run WebSocket Server container"; exit 1; }

echo "Both containers are running 🚀"
echo "User data script execution finished at $(date)"