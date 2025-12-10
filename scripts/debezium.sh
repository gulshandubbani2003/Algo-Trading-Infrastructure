#!/bin/bash
# EC2 User Data Script for Docker Compose + ECR Image - FIXED VERSION

# Log everything
exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1
echo "Starting user data script execution at $(date)"

############################################
# 1. Install Docker & Docker Compose
############################################
sudo yum update -y
sudo amazon-linux-extras enable docker
sudo yum install -y docker
sudo systemctl start docker
sudo systemctl enable docker
sudo usermod -a -G docker ec2-user
chkconfig docker on

# Install docker-compose plugin (Amazon Linux 2/2023 way)
yum install docker-compose-plugin -y

# Install docker-compose standalone binary for Amazon Linux 2
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose

############################################
# 2. Create necessary directories
############################################
sudo -u ec2-user mkdir -p /home/ec2-user/debezium-setup/plugins

############################################
# 3. Write CORRECTED docker-compose.yml
############################################
cat <<COMPOSE_EOF > /home/ec2-user/docker-compose.yml
services:
  zookeeper:
    image: confluentinc/cp-zookeeper:7.4.0
    hostname: zookeeper
    container_name: zookeeper
    environment:
      ZOOKEEPER_CLIENT_PORT: 2181
      ZOOKEEPER_TICK_TIME: 2000
    healthcheck:
      test: echo srvr | nc localhost 2181 || exit 1
      interval: 10s
      timeout: 5s
      retries: 5

  kafka:
    image: confluentinc/cp-kafka:7.4.0
    hostname: kafka
    container_name: kafka
    depends_on:
      zookeeper:
        condition: service_healthy
    ports:
      - "9092:9092"
    environment:
      KAFKA_BROKER_ID: 1
      KAFKA_ZOOKEEPER_CONNECT: zookeeper:2181
      KAFKA_LISTENER_SECURITY_PROTOCOL_MAP: PLAINTEXT:PLAINTEXT
      KAFKA_ADVERTISED_LISTENERS: PLAINTEXT://kafka:9092
      KAFKA_INTER_BROKER_LISTENER_NAME: PLAINTEXT
      KAFKA_LISTENERS: PLAINTEXT://0.0.0.0:9092
      KAFKA_OFFSETS_TOPIC_REPLICATION_FACTOR: 1
      KAFKA_TRANSACTION_STATE_LOG_MIN_ISR: 1
      KAFKA_TRANSACTION_STATE_LOG_REPLICATION_FACTOR: 1
      KAFKA_GROUP_INITIAL_REBALANCE_DELAY_MS: 0
    healthcheck:
      test: kafka-topics --bootstrap-server kafka:9092 --list || exit 1
      interval: 10s
      timeout: 5s
      retries: 5
      start_period: 15s

  connect:
    image: quay.io/debezium/connect:2.6
    hostname: connect
    container_name: connect
    ports:
      - "8083:8083"
    environment:
      GROUP_ID: 1
      BOOTSTRAP_SERVERS: kafka:9092
      CONFIG_STORAGE_TOPIC: my_connect_configs
      OFFSET_STORAGE_TOPIC: my_connect_offsets
      STATUS_STORAGE_TOPIC: my_connect_statuses
      KEY_CONVERTER_SCHEMAS_ENABLE: "false"
      VALUE_CONVERTER_SCHEMAS_ENABLE: "false"
      CONNECT_REST_ADVERTISED_HOST_NAME: connect
    depends_on:
      kafka:
        condition: service_healthy
    volumes:
      - ./debezium-setup/plugins:/kafka/connect/
    healthcheck:
      test: curl -f http://localhost:8083/ || exit 1
      interval: 10s
      timeout: 5s
      retries: 5
      start_period: 15s
COMPOSE_EOF

chown ec2-user:ec2-user /home/ec2-user/docker-compose.yml

############################################
# 4. Create placeholder connector setup script
############################################
cat <<SCRIPT_EOF > /home/ec2-user/debezium-setup/register-connector.sh
#!/bin/bash
echo "Connector setup script - customize this for your specific connectors"
echo "Connect service is available at: http://connect:8083"
curl -f http://connect:8083/connectors || echo "Connect service not ready"
SCRIPT_EOF

chmod +x /home/ec2-user/debezium-setup/register-connector.sh
chown -R ec2-user:ec2-user /home/ec2-user/debezium-setup/

############################################
# 5. ECR Image Setup (CORRECTED)
############################################
AWS_REGION="ap-south-1"
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
ECR_REPO_NAME="apt-kafka-consumer"
IMAGE_TAG="latest"
ECR_IMAGE_URI="${ECR_REGISTRY}/${ECR_REPO_NAME}:${IMAGE_TAG}"

echo "Logging in to ECR..."
aws ecr get-login-password --region "${AWS_REGION}" | docker login --username AWS --password-stdin "${ECR_REGISTRY}"


echo "Pulling ECR image: ${ECR_IMAGE_URI}"
docker pull "${ECR_IMAGE_URI}"

############################################
# 6. Start docker-compose services FIRST
############################################
cd /home/ec2-user

echo "Starting Kafka infrastructure..."
docker-compose up -d zookeeper kafka

# Wait for Kafka to be ready
echo "Waiting for Kafka to be healthy..."
sleep 30

echo "Starting Connect service..."
docker-compose up -d

# Wait for Connect to be ready
echo "Waiting for Connect to be healthy..."
sleep 30

############################################
# 7. Run ECR container with CORRECTED network settings
############################################
echo "Running ECR container with correct network configuration..."
docker rm -f kafka-consumer || true
docker run -d \
  --name kafka-consumer \
  --network ec2-user_default \
  --restart=always \
  "${ECR_IMAGE_URI}"


############################################
# 8. Final status check
############################################
echo "Waiting for all services to stabilize..."
sleep 60

echo "=== FINAL STATUS ==="
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo "=== CONTAINER HEALTH CHECK ==="
docker logs kafka-consumer --tail 10

echo "=== KAFKA TOPICS ==="
docker exec kafka kafka-topics --bootstrap-server kafka:9092 --list || echo "Kafka not ready yet"

echo "=== CONNECT STATUS ==="
curl -s http://localhost:8083/connectors || echo "Connect not ready yet"

sudo wget -O /home/ec2-user/debezium-setup/plugins/debezium-connector-postgres.tgz https://repo1.maven.org/maven2/io/debezium/debezium-connector-postgres/2.4.2.Final/debezium-connector-postgres-2.4.2.Final-plugin.tar.gz

tar -xvzf /home/ec2-user/debezium-setup/plugins/debezium-connector-postgres.tgz -C /home/ec2-user/debezium-setup/plugins/
docker restart connect


sleep 15 && curl -s http://localhost:8083/connector-plugins | grep -i postgres || echo "Postgres plugin not found"

curl -s http://localhost:8083/connectors



curl -X POST http://localhost:8083/connectors -H "Content-Type: application/json" -d '{"name":"postgres-connector-1","config":{"connector.class":"io.debezium.connector.postgresql.PostgresConnector","database.hostname":"database-4.c30cu0u044vi.ap-south-1.rds.amazonaws.com","database.port":"5432","database.user":"postgres","database.password":"Admin_12345","database.dbname":"postgres","plugin.name":"pgoutput","publication.name":"debezium_pub","slot.name":"debezium_slot_2","database.server.name":"postgres-connector","topic.prefix":"postgres-connector","include.schema.changes":"false","database.sslmode":"require"}}'

echo "Checking connector status..."
sleep 5
curl -s http://localhost:8083/connectors/postgres-connector-1/status

docker restart kafka-consumer

echo "Restart process completed."

echo "User data script finished at $(date)"
echo "✅ Setup complete! Check logs above for any issues."
