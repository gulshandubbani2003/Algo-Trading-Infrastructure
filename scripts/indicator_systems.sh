#!/bin/bash
# EC2 User Data Script for running multiple Docker containers from ECR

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

# List of ECR images
IMAGES=(
  "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/tusta-ltp-service:latest"
  "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/tusta-strategy-preprocessor:latest"
  "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/tusta-strategy-evaluator:latest"
  "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/tusta-strategy-loader:latest"
  "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/tusta-market-data-service:latest"
)

# 3. Log in to Amazon ECR
echo "Logging in to ECR..."
aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com

if [ $? -ne 0 ]; then
    echo "ECR login failed!"
    exit 1
fi
echo "ECR login successful."

# 4. Pull and run each Docker image
PORT=8080
for IMAGE in "${IMAGES[@]}"; do
    NAME=$(basename $IMAGE | cut -d: -f1)   # container name from repo
    echo "Pulling Docker image: ${IMAGE}"
    docker pull ${IMAGE}

    if [ $? -ne 0 ]; then
        echo "Failed to pull Docker image: ${IMAGE}"
        exit 1
    fi
    echo "Running container ${NAME} on port ${PORT}..."
    docker run -d -p ${PORT}:8080 --name ${NAME} --restart=always ${IMAGE}

    if [ $? -ne 0 ]; then
        echo "Failed to run Docker container: ${NAME}"
        exit 1
    fi
    echo "Container ${NAME} is running."
    
    PORT=$((PORT+1))   # increment host port for next container
done

echo "All containers started successfully. 🚀"
echo "User data script execution finished at $(date)"
