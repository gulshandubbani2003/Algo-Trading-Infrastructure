#!/bin/bash
# EC2 User Data Script for running multiple Docker containers from ECR

# Set up logging
exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1
echo "Starting user data script execution at $(date)"

# 1. Install Docker
sudo yum update -y
sudo amazon-linux-extras enable docker
sudo yum install -y docker
sudo systemctl start docker
sudo systemctl enable docker
sudo usermod -a -G docker ec2-user
chkconfig docker on

# 2. AWS ECR Variables
AWS_REGION="ap-south-1"
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

# 3. ECR Login
echo "Logging in to ECR..."
aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${ECR_REGISTRY}
if [ $? -ne 0 ]; then
    echo "ECR login failed!"
    exit 1
fi
echo "ECR login successful."

# 4. Docker Images to run
IMAGES=(
  "position-maintenance-service:latest"
  "service2-webhook-strategies:latest"
  "service3-tg-sl-monitoring:latest"
)

# 5. Pull & Run containers
for IMAGE in "${IMAGES[@]}"; do
    FULL_IMAGE="${ECR_REGISTRY}/${IMAGE}"
    CONTAINER_NAME=$(echo $IMAGE | cut -d':' -f1)  # use image name as container name

    echo "Pulling image: ${FULL_IMAGE}"
    docker pull ${FULL_IMAGE}
    if [ $? -ne 0 ]; then
        echo "Failed to pull ${FULL_IMAGE}"
        exit 1
    fi

    echo "Running container: ${CONTAINER_NAME}"
    docker run -d --name ${CONTAINER_NAME} --restart=always ${FULL_IMAGE}
    if [ $? -ne 0 ]; then
        echo "Failed to run container ${CONTAINER_NAME}"
        exit 1
    fi
done

echo "All containers are running 🚀"
echo "User data script execution finished at $(date)"
