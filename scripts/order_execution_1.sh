#!/bin/bash
# EC2 User Data Script for running multiple Docker containers from ECR

# Set up logging to see output in the system log
exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1

echo "Starting user data script execution at $(date)"

# 1. Update packages and install Docker
sudo yum update -y
sudo amazon-linux-extras enable docker
sudo yum install -y docker
sudo systemctl start docker
sudo systemctl enable docker
sudo usermod -a -G docker ec2-user
chkconfig docker on

# 2. Variables
AWS_REGION="ap-south-1"
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

# Images you want to pull
IMAGES=(
  "apt-websocket-manager:latest"
  "apt-position-update:latest"
  "apt-active-users:latest"
)

# 3. Log in to Amazon ECR (only once per registry)
echo "Logging in to ECR..."
aws ecr get-login-password --region ${AWS_REGION} \
  | docker login --username AWS --password-stdin ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com

if [ $? -ne 0 ]; then
    echo "ECR login failed!"
    exit 1
fi
echo "ECR login successful."

# 4. Pull and run all Docker images
PORT=8080
for IMAGE in "${IMAGES[@]}"; do
    ECR_IMAGE_URI="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${IMAGE}"

    echo "Pulling Docker image: ${ECR_IMAGE_URI}"
    docker pull ${ECR_IMAGE_URI}
    if [ $? -ne 0 ]; then
        echo "Failed to pull Docker image: ${ECR_IMAGE_URI}"
        exit 1
    fi
    echo "Docker image pulled successfully."

    # Run container (map to incrementing ports: 8080, 8081, 8082 → host 80xx)
    echo "Running container for ${IMAGE} on port ${PORT}..."
    docker run -d -p ${PORT}:${PORT} --name $(echo ${IMAGE} | cut -d: -f1) --restart=always ${ECR_IMAGE_URI}

    if [ $? -ne 0 ]; then
        echo "Failed to run Docker container: ${IMAGE}"
        exit 1
    fi

    echo "Container for ${IMAGE} is running on port ${PORT}. 🚀"
    PORT=$((PORT+1))
done

echo "User data script execution finished at $(date)"
