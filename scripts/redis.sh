#!/bin/bash
# EC2 User Data Script for Redis Server Setup

# Set up logging to see output in the system log
exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1

echo "Starting Redis user data script execution at $(date)"

# Update packages and install Redis
sudo apt update
sudo apt install -y redis-server

# Configure Redis
sudo sed -i 's/^bind .*/bind 0.0.0.0/' /etc/redis/redis.conf
sudo sed -i 's/^protected-mode .*/protected-mode yes/' /etc/redis/redis.conf

# Set Redis password (replace if exists, otherwise add)
if grep -q '^requirepass' /etc/redis/redis.conf; then
    sudo sed -i 's/^requirepass .*/requirepass Tustaredis123/' /etc/redis/redis.conf
else
    echo "requirepass Tustaredis123" | sudo tee -a /etc/redis/redis.conf >/dev/null
fi

# Restart Redis service
sudo systemctl restart redis-server
sudo systemctl enable --now redis-server

# Test Redis connection
redis-cli -a 'Tustaredis123' ping

# Show Redis status
sudo systemctl status redis-server --no-pager

echo "Redis setup completed at $(date)"

