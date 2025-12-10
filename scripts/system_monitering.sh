#!/bin/bash
# EC2 User Data Script for System Monitoring Setup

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

# 2. Install monitoring tools
echo "Installing monitoring tools..."
sudo yum install -y htop iotop netstat-nat sysstat

# 3. Install CloudWatch Agent
echo "Installing CloudWatch Agent..."
wget https://s3.amazonaws.com/amazoncloudwatch-agent/amazon_linux/amd64/latest/amazon-cloudwatch-agent.rpm
sudo rpm -U ./amazon-cloudwatch-agent.rpm
rm -f amazon-cloudwatch-agent.rpm

# 4. Configure CloudWatch Agent (basic configuration)
sudo mkdir -p /opt/aws/amazon-cloudwatch-agent/etc
cat <<EOF | sudo tee /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json
{
  "metrics": {
    "namespace": "SystemMonitoring",
    "metrics_collected": {
      "cpu": {
        "measurement": [
          "cpu_usage_idle",
          "cpu_usage_iowait",
          "cpu_usage_user",
          "cpu_usage_system"
        ],
        "totalcpu": false
      },
      "disk": {
        "measurement": [
          "used_percent"
        ],
        "resources": [
          "*"
        ]
      },
      "diskio": {
        "measurement": [
          "io_time"
        ],
        "resources": [
          "*"
        ]
      },
      "mem": {
        "measurement": [
          "mem_used_percent"
        ]
      },
      "netstat": {
        "measurement": [
          "tcp_established",
          "tcp_time_wait"
        ]
      },
      "processes": {
        "measurement": [
          "running",
          "sleeping",
          "dead"
        ]
      }
    }
  },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/user-data.log",
            "log_group_name": "/aws/ec2/system-monitoring/user-data",
            "log_stream_name": "{instance_id}"
          }
        ]
      }
    }
  }
}
EOF

# 5. Start CloudWatch Agent
sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config \
  -m ec2 \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json \
  -s

# 6. Variables (if Docker containers are needed for monitoring)
AWS_REGION="ap-south-1"
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
ECR_URI="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

# 7. Log in to Amazon ECR (if monitoring containers are needed)
echo "Logging in to ECR..."
aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${ECR_URI}

if [ $? -ne 0 ]; then
    echo "ECR login failed!"
    exit 1
fi
echo "ECR login successful."

# Add your custom monitoring Docker containers here if needed
# Example:
# docker pull ${ECR_URI}/monitoring-service:latest
# docker run -d --name monitoring-service --restart=always ${ECR_URI}/monitoring-service:latest

# 8. Setup logs-refactor auto-run script
echo "Setting up logs-refactor auto-run script..."
sudo mkdir -p /usr/local/bin
cat <<'LOGSREFACTOREOF' | sudo tee /usr/local/bin/auto-run-logs-refactor.sh
#!/bin/bash

while true
do
    echo "----- Running logs-refactor job: $(date) -----"
    docker rm -f logs-refactor2 2>/dev/null
    docker run -d \
      --name logs-refactor2 \
      -e AWS_S3_BUCKET_NAME=smc-user-logs-v5 \
      -e SOURCE_BUCKET=smc-user-logs-v5 \
      -e DEST_BUCKET=smc-user-logs-v5 \
      -e AWS_REGION=ap-south-1 \
      -e AWS_ACCESS_KEY_ID="${AWS_ACCESS_KEY_ID:-}" \
      -e AWS_SECRET_ACCESS_KEY="${AWS_SECRET_ACCESS_KEY:-}" \
      230058630361.dkr.ecr.ap-south-1.amazonaws.com/logs-refactoring:latest
    sleep 1800
done
LOGSREFACTOREOF

sudo chmod +x /usr/local/bin/auto-run-logs-refactor.sh

# 9. Start logs-refactor script with nohup
echo "Starting logs-refactor script in background..."
nohup /usr/local/bin/auto-run-logs-refactor.sh > /var/log/logs-refactor.log 2>&1 &

echo "System monitoring setup completed successfully. 🚀"
echo "User data script execution finished at $(date)"