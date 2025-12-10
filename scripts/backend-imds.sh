#!/bin/bash
# EC2 User Data Script for running backend containers + Nginx + Certbot

# Set up logging
exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1

echo "Starting user data script execution at $(date)"

# ----------------------------
# 1. Install Docker
# ----------------------------
sudo yum update -y
sudo amazon-linux-extras enable docker
sudo yum install -y docker
sudo systemctl start docker
sudo systemctl enable docker
sudo usermod -a -G docker ec2-user
chkconfig docker on

# ----------------------------
# 2. Variables
# ----------------------------
AWS_REGION="ap-south-1"

# FIXED ACCOUNT ID (Works in private subnet)
AWS_ACCOUNT_ID="$(curl -s http://169.254.169.254/latest/dynamic/instance-identity/document | grep accountId | awk -F\" '{print $4}')"

ECR_URI="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

IMAGES=(
  "apt-backend-node:latest"
  "apt-backend-fastapi:latest"
)

# ----------------------------
# 3. Login to Amazon ECR
# ----------------------------
echo "Logging in to ECR..."
aws ecr get-login-password --region ${AWS_REGION} \
  | docker login --username AWS --password-stdin ${ECR_URI}

if [ $? -ne 0 ]; then
    echo "ECR login failed!"
    exit 1
fi

echo "ECR login successful."

# ----------------------------
# 4. Pull and run containers
# ----------------------------
for IMAGE in "${IMAGES[@]}"; do
    FULL_IMAGE_URI="${ECR_URI}/${IMAGE}"
    CONTAINER_NAME=$(echo $IMAGE | cut -d':' -f1)

    echo "Pulling image: ${FULL_IMAGE_URI}"
    docker pull ${FULL_IMAGE_URI}
    if [ $? -ne 0 ]; then
        echo "Failed to pull Docker image: ${FULL_IMAGE_URI}"
        exit 1
    fi

    echo "Running container: ${CONTAINER_NAME}"
    case "${CONTAINER_NAME}" in
        apt-backend-node)
            docker run -d -p 3000:3000 --name ${CONTAINER_NAME} --restart=always ${FULL_IMAGE_URI}
            ;;
        apt-backend-fastapi)
            docker run -d -p 8000:8000 --name ${CONTAINER_NAME} --restart=always ${FULL_IMAGE_URI}
            ;;
        *)
            docker run -d --name ${CONTAINER_NAME} --restart=always ${FULL_IMAGE_URI}
            ;;
    esac
done

echo "Backend containers started successfully 🚀"

# ----------------------------
# 5. Install Nginx
# ----------------------------
echo "Installing Nginx..."
sudo amazon-linux-extras enable nginx1 -y
sudo yum install -y nginx
sudo systemctl start nginx
sudo systemctl enable nginx

# Configure Nginx reverse proxy
cat <<EOF | sudo tee /etc/nginx/conf.d/backend.conf
server {
    listen 80;
    server_name api.atoms.trade;

    # HEALTH CHECK ENDPOINT
    location /health {
        return 200 'OK';
        add_header Content-Type text/plain;
    }

    location /v2/chart {
        proxy_pass http://127.0.0.1:5000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }

    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_cache_bypass \$http_upgrade;
    }

    location /ws {
       proxy_pass http://13.201.244.155:3000;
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

    location /postgres-listener {
        proxy_pass http://65.1.215.184:8080/;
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

sudo nginx -t && sudo systemctl restart nginx

# ----------------------------
# 6. Install Certbot + Enable SSL
# ----------------------------
echo "Installing Certbot..."
sudo amazon-linux-extras enable epel -y
sudo yum install -y certbot python3-certbot-nginx

sudo certbot --nginx -d api.atoms.trade --non-interactive --agree-tos -m admin@atoms.trade

echo "0 3 * * * root certbot renew --quiet" | sudo tee -a /etc/crontab

echo "Nginx + Certbot setup completed ✅"
echo "User data script execution finished at $(date)"

