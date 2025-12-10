#!/bin/bash
# EC2 User Data Script for running multiple Docker containers from ECR

# Set up logging to see output in the system log
exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1

echo "Starting user data script execution at $(date)"

# 1. Update packages and install Docker
sudo yum update -y
sudo yum install docker -y
sudo systemctl start docker
sudo systemctl enable docker
sudo usermod -a -G docker ec2-user
chkconfig docker on

# 2. Define variables
AWS_REGION="ap-south-1"

# Use instance metadata (IMDS) to get account id — works in private subnets (NO STS)
AWS_ACCOUNT_ID="$(curl -s http://169.254.169.254/latest/dynamic/instance-identity/document | grep accountId | awk -F\" '{print $4}')"

ECR_URI="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

IMAGES=(
  "apt-ltp-main:latest"
  "apt-ltp-option-data:latest"
  "apt-ltp-websocket:latest"
)

# 3. Log in to Amazon ECR
echo "Logging in to ECR..."
aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${ECR_URI}
if [ $? -ne 0 ]; then
    echo "ECR login failed!"
    exit 1
fi
echo "ECR login successful."

# 4. Pull and run Docker images
for IMAGE in "${IMAGES[@]}"; do
    FULL_IMAGE_URI="${ECR_URI}/${IMAGE}"
    CONTAINER_NAME=$(echo $IMAGE | cut -d':' -f1)

    echo "Pulling image: ${FULL_IMAGE_URI}"
    docker pull ${FULL_IMAGE_URI}
    if [ $? -ne 0 ]; then
        echo "Failed to pull Docker image: ${FULL_IMAGE_URI}"
        exit 1
    fi
    echo "Image pulled successfully: ${FULL_IMAGE_URI}"

    echo "Running container: ${CONTAINER_NAME}"
    case "${CONTAINER_NAME}" in
        apt-ltp-main)
            # Main service runs on port 3000 for data processing
            docker run -d -p 8765:8765 --name ${CONTAINER_NAME} --restart=always ${FULL_IMAGE_URI}
            ;;
        apt-ltp-option-data)
            # Option data service runs on port 3001
            docker run -d -p 3001:3000 --name ${CONTAINER_NAME} --restart=always ${FULL_IMAGE_URI}
            ;;
        apt-ltp-websocket)
            # WebSocket server runs on port 3000
            docker run -d -p 3000:3000 --name ${CONTAINER_NAME} --restart=always ${FULL_IMAGE_URI}
            ;;
        *)
            docker run -d --name ${CONTAINER_NAME} --restart=always ${FULL_IMAGE_URI}
            ;;
    esac

    if [ $? -ne 0 ]; then
        echo "Failed to run container: ${CONTAINER_NAME}"
        exit 1
    fi
    echo "Container running: ${CONTAINER_NAME}"
done

echo "All containers started successfully 🚀"
echo "User data script execution finished at $(date)"

