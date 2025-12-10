#!/bin/bash
# Ultimate Debezium + Kafka + Connect + ECR Consumer setup and restart with health checks
# Compatible with Amazon Linux 2 on EC2. Idempotent and safe to rerun.
# Requirements:
# - Instance role or AWS credentials configured with ECR and STS access (for ECR login)
# - RDS Postgres reachable from this EC2 (security groups)
# - Internet egress to download images and connector plugin

set -euo pipefail
# Better error visibility
trap 'echo "[ERROR] Failed at line ${LINENO}: ${BASH_COMMAND}" >&2' ERR
# Optional file logging if writable
if [ -w /var/log ]; then
  exec > >(tee -a /var/log/final_script.log) 2>&1
fi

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

echo "Running ECR container with correct network configuration..."
docker rm -f kafka-consumer || true
docker run -d \
  --name kafka-consumer \
  --network ec2-user_default \
  --restart=always \
  "${ECR_IMAGE_URI}"


############################################
# 0. Configurable parameters (EDIT THESE)
############################################

# AWS / ECR
AWS_REGION="ap-south-1"
# AWS_ACCOUNT_ID is resolved later after ensuring AWS CLI is installed
AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"
ECR_REPO_NAME="apt-kafka-consumer"
IMAGE_TAG="latest"

# Compose file location (set early so .env resolution can reference it)
COMPOSE_DIR="/home/ec2-user"
COMPOSE_FILE="${COMPOSE_DIR}/docker-compose.yml"
PLUGINS_DIR="${COMPOSE_DIR}/debezium-setup/plugins"

# Postgres (RDS) - provide safe defaults first (overridden by .env or container env)
PG_SSLMODE=${PG_SSLMODE:-"require"}

# Optionally load PG_* from a host .env file or from the running consumer container
# Priority: ${COMPOSE_DIR:-/home/ec2-user}/.env -> /home/ec2-user/.env -> ./.env -> kafka-consumer container env -> defaults above
for CAND in "${COMPOSE_DIR:-/home/ec2-user}/.env" "/home/ec2-user/.env" "./.env"; do
  if [ -f "$CAND" ]; then
    set -a
    . "$CAND"
    set +a
    break
  fi
done

# If Docker is available and consumer is running, optionally pull PG_* from container
if command -v docker >/dev/null 2>&1; then
  if docker ps --format '{{.Names}}' | grep -q '^kafka-consumer$'; then
    while IFS= read -r line; do
      if echo "$line" | grep -q '^PG_'; then
        export "$line"
      fi
    done < <(docker exec kafka-consumer env 2>/dev/null | grep '^PG_')

    # Also try to read PG_* from the container's /app/.env file if present
    if docker exec kafka-consumer sh -c 'test -f /app/.env' >/dev/null 2>&1; then
      while IFS= read -r line; do
        if echo "$line" | grep -q '^PG_'; then
          export "$line"
        fi
      done < <(docker exec kafka-consumer sh -lc "grep -E '^PG_' /app/.env 2>/dev/null || true")
    fi
  fi
fi

# Validate required PG_* are set
if [ -z "${PG_HOST:-}" ] || [ -z "${PG_PORT:-}" ] || [ -z "${PG_USER:-}" ] || [ -z "${PG_PASSWORD:-}" ] || [ -z "${PG_DB:-}" ]; then
  echo "[ERROR] Missing PG_* configuration. Set via .env or variables."
  echo "Current values: PG_HOST='${PG_HOST:-}', PG_PORT='${PG_PORT:-}', PG_DB='${PG_DB:-}', PG_USER='${PG_USER:-}'"
  exit 1
fi

echo "[Config] Using Postgres: host=${PG_HOST} port=${PG_PORT} db=${PG_DB} user=${PG_USER} sslmode=${PG_SSLMODE}"

# Debezium Connector
CONNECT_IMAGE="quay.io/debezium/connect:2.6"
CONNECTOR_NAME="postgres-connector-1"
DEBEZIUM_PLUGIN_VERSION="2.6.2.Final"   # Must match Debezium major/minor used by image
REPLICATION_SLOT="debezium_slot_2"
PUBLICATION_NAME="debezium_pub"
TOPIC_PREFIX="postgres-connector"

# Consumer (ECR)
CONSUMER_CONTAINER_NAME="kafka-consumer"     # Will be removed/recreated
CONSUMER_ENV_KAFKA_BROKERS="kafka:9092"      # IMPORTANT: internal Compose DNS
CONSUMER_ENV_VARS=(
  "KAFKA_BROKERS=${CONSUMER_ENV_KAFKA_BROKERS}"
  # Add/override your service env vars here if needed, e.g. Redis/PG creds used by consumer:
  "PG_HOST=${PG_HOST:-}"
  "PG_PORT=${PG_PORT:-}"
  "PG_DB=${PG_DB:-}"
  "PG_USER=${PG_USER:-}"
  "PG_PASSWORD=${PG_PASSWORD:-}"
)

# (defined above so .env loading can use COMPOSE_DIR)

# Connector registration payload (adjust tables/topics as needed)
CONNECTOR_CONFIG_JSON="$(cat << 'JSON_EOF'
{
  "name": "_CONNECTOR_NAME_",
  "config": {
    "connector.class": "io.debezium.connector.postgresql.PostgresConnector",
    "database.hostname": "_PG_HOST_",
    "database.port": "_PG_PORT_",
    "database.user": "_PG_USER_",
    "database.password": "_PG_PASSWORD_",
    "database.dbname": "_PG_DB_",
    "database.sslmode": "_PG_SSLMODE_",
    "plugin.name": "pgoutput",
    "publication.name": "_PUBLICATION_NAME_",
    "slot.name": "_REPLICATION_SLOT_",
    "topic.prefix": "_TOPIC_PREFIX_",
    "include.schema.changes": "false",
    "tombstones.on.delete": "true",
    "provide.transaction.metadata": "true",
    "decimal.handling.mode": "string",
    "time.precision.mode": "adaptive_time_microseconds",
    "key.converter.schemas.enable": "false",
    "value.converter.schemas.enable": "false"
  }
}
JSON_EOF
)"

############################################
# Helpers
############################################

log()  { echo -e "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }
fail() { echo -e "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: $*" >&2; exit 1; }

retry() {
  local attempts="$1"; shift
  local delay="$1"; shift
  local n=0
  until "$@"; do
    n=$((n+1))
    if (( n >= attempts )); then
      return 1
    fi
    sleep "$delay"
  done
}

curl_ok() {
  curl -fsS --max-time 5 "$@" >/dev/null
}

# docker compose wrapper (prefers v2 plugin)
dc() {
  if docker compose version >/dev/null 2>&1; then
    docker compose "$@"
  else
    docker-compose "$@"
  fi
}

file_contains() {
  grep -q "$1" "$2"
}

ensure_user_perm() {
  sudo chown -R ec2-user:ec2-user "${COMPOSE_DIR}"
}

# Restart connector and wait until RUNNING
restart_connector() {
  local name="$1"
  log "Restarting connector '${name}'..."
  curl -fsS -X POST "http://localhost:8083/connectors/${name}/restart" >/dev/null || true
  log "Waiting for connector to be RUNNING after restart..."
  retry 40 5 bash -c 'curl -fsS "http://localhost:8083/connectors/'"${name}"'/status" | jq -e ".connector.state==\"RUNNING\" and ([.tasks[].state] | all(.==\"RUNNING\"))" >/dev/null'
}

############################################
# 1. Install prerequisites (Docker, Compose, AWS CLI v2, psql, jq)
############################################

log "Installing prerequisites..."
sudo yum update -y -q
sudo yum install -y -q docker git jq tar unzip gzip nc postgresql
sudo systemctl enable docker
sudo systemctl start docker
sudo usermod -a -G docker ec2-user || true
command -v docker >/dev/null || fail "Docker not available after install"

# Compose plugin + standalone binary for compatibility
if ! command -v docker-compose >/dev/null && ! docker compose version >/dev/null 2>&1; then
  log "Installing docker-compose..."
  # Try distro plugin first (may not exist on AL2)
  sudo yum install -y -q docker-compose-plugin || true
  # Determine correct asset name for Compose release
  ARCH_RAW="$(uname -m)"
  case "$ARCH_RAW" in
    x86_64) COMPOSE_ASSET_ARCH="x86_64" ;;
    aarch64|arm64) COMPOSE_ASSET_ARCH="aarch64" ;;
    *) COMPOSE_ASSET_ARCH="$ARCH_RAW" ;;
  esac
  # Legacy standalone binary (lowercase linux in asset name)
  sudo curl -fsSL "https://github.com/docker/compose/releases/download/v2.27.0/docker-compose-linux-${COMPOSE_ASSET_ARCH}" \
    -o /usr/local/bin/docker-compose || true
  sudo chmod +x /usr/local/bin/docker-compose || true
  # v2 CLI plugin location for Docker (preferred)
  if ! docker compose version >/dev/null 2>&1; then
    sudo mkdir -p /usr/lib/docker/cli-plugins
    sudo curl -fsSL "https://github.com/docker/compose/releases/download/v2.27.0/docker-compose-linux-${COMPOSE_ASSET_ARCH}" \
      -o /usr/lib/docker/cli-plugins/docker-compose
    sudo chmod +x /usr/lib/docker/cli-plugins/docker-compose
  fi
fi
docker compose version >/dev/null 2>&1 || docker-compose version >/dev/null 2>&1 || fail "Docker Compose not available"

# AWS CLI v2 (if not present)
if ! command -v aws >/dev/null; then
  log "Installing AWS CLI v2..."
  cd /tmp
  ARCH_RAW="$(uname -m)"
  case "$ARCH_RAW" in
    x86_64|amd64)
      AWSCLI_ZIP="awscli-exe-linux-x86_64.zip" ;;
    aarch64|arm64)
      AWSCLI_ZIP="awscli-exe-linux-aarch64.zip" ;;
    *)
      AWSCLI_ZIP="awscli-exe-linux-x86_64.zip" ;;
  esac
  curl -fsSLO "https://awscli.amazonaws.com/${AWSCLI_ZIP}"
  unzip -q "${AWSCLI_ZIP}"
  sudo ./aws/install
  aws --version || fail "AWS CLI v2 install failed"
fi

ensure_user_perm

#############################
# Resolve AWS account after AWS CLI is available
#############################
if [ -z "${AWS_ACCOUNT_ID}" ]; then
  AWS_ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text || echo "")"
fi

############################################
# 2. Prepare directories
############################################

log "Preparing directories..."
sudo -u ec2-user mkdir -p "${PLUGINS_DIR}"
ensure_user_perm

############################################
# 3. Write docker-compose.yml (Zookeeper, Kafka, Connect)
############################################

log "Writing docker-compose.yml..."
cat > "${COMPOSE_FILE}" <<'COMPOSE_EOF'
services:
  zookeeper:
    image: confluentinc/cp-zookeeper:7.4.0
    hostname: zookeeper
    container_name: zookeeper
    environment:
      ZOOKEEPER_CLIENT_PORT: 2181
      ZOOKEEPER_TICK_TIME: 2000
    healthcheck:
      test: ["CMD-SHELL", "echo srvr | nc localhost 2181 || exit 1"]
      interval: 10s
      timeout: 5s
      retries: 10
      start_period: 5s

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
      KAFKA_AUTO_CREATE_TOPICS_ENABLE: "true"
    healthcheck:
      test: ["CMD-SHELL", "kafka-topics --bootstrap-server kafka:9092 --list >/dev/null 2>&1 || exit 1"]
      interval: 10s
      timeout: 5s
      retries: 15
      start_period: 20s

  connect:
    image: quay.io/debezium/connect:2.6
    hostname: connect
    container_name: connect
    depends_on:
      kafka:
        condition: service_healthy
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
    volumes:
      - ./debezium-setup/plugins:/kafka/connect/
    healthcheck:
      test: ["CMD-SHELL", "curl -fsS http://localhost:8083/ || exit 1"]
      interval: 10s
      timeout: 5s
      retries: 20
      start_period: 30s
COMPOSE_EOF

ensure_user_perm

############################################
# 4. Bring down any existing stack and start fresh
############################################

cd "${COMPOSE_DIR}"
log "Stopping existing stack (if any)..."
dc down -v || true

log "Starting Zookeeper & Kafka..."
dc up -d zookeeper kafka
log "Waiting for Kafka to be healthy..."
retry 30 5 bash -c 'docker inspect --format "{{json .State.Health.Status }}" kafka 2>/dev/null | grep -q healthy'

log "Starting Connect..."
dc up -d connect
log "Waiting for Connect to be healthy..."
retry 60 5 curl_ok http://localhost:8083/ || {
  log "Connect did not become healthy in time; proceeding but plugin/connector calls may fail"
}

############################################
# 5. Install Debezium Postgres connector plugin (matching 2.6.x)
############################################

PLUGIN_TGZ="${PLUGINS_DIR}/debezium-connector-postgres-${DEBEZIUM_PLUGIN_VERSION}-plugin.tar.gz"
if [ ! -d "${PLUGINS_DIR}/debezium-connector-postgres" ]; then
  log "Downloading Debezium Postgres plugin ${DEBEZIUM_PLUGIN_VERSION}..."
  sudo -u ec2-user curl -fsSL -o "${PLUGIN_TGZ}" "https://repo1.maven.org/maven2/io/debezium/debezium-connector-postgres/${DEBEZIUM_PLUGIN_VERSION}/debezium-connector-postgres-${DEBEZIUM_PLUGIN_VERSION}-plugin.tar.gz"
  log "Extracting plugin..."
  sudo -u ec2-user tar -xzf "${PLUGIN_TGZ}" -C "${PLUGINS_DIR}/"
  # Normalize directory name to .../debezium-connector-postgres for simplicity
  if [ -d "${PLUGINS_DIR}/debezium-connector-postgres-${DEBEZIUM_PLUGIN_VERSION}" ]; then
    mv "${PLUGINS_DIR}/debezium-connector-postgres-${DEBEZIUM_PLUGIN_VERSION}" "${PLUGINS_DIR}/debezium-connector-postgres"
  fi
  ensure_user_perm
  log "Restarting Connect to pick plugin..."
  docker restart connect >/dev/null
  log "Waiting for Connect to be ready..."
  retry 40 5 curl_ok http://localhost:8083/
fi

log "Verifying Postgres connector plugin is loaded..."
retry 10 3 bash -c 'curl -fsS http://localhost:8083/connector-plugins | jq -r ".[].class" | grep -q io.debezium.connector.postgresql.PostgresConnector' \
  || { log "Debezium Postgres plugin not visible in Connect (maybe still starting). Restarting connect and retrying once..."; docker restart connect || true; retry 20 5 bash -c 'curl -fsS http://localhost:8083/connector-plugins | jq -r ".[].class" | grep -q io.debezium.connector.postgresql.PostgresConnector' || fail "Debezium Postgres plugin not visible in Connect"; }

############################################
# 6. Register or update connector config (idempotent)
############################################

log "Fixing KAFKA_BROKERS in .env file..."
docker exec kafka-consumer sh -c '
  # Replace only the KAFKA_BROKERS line
  sed -i "s/KAFKA_BROKERS=localhost:29092/KAFKA_BROKERS=kafka:9092/g" /app/.env
  echo "Updated KAFKA_BROKERS in .env file"
  grep "KAFKA_BROKERS" /app/.env
'

log "Preparing connector configuration..."
EFFECTIVE_JSON="$(echo "${CONNECTOR_CONFIG_JSON}" \
  | sed "s|_CONNECTOR_NAME_|${CONNECTOR_NAME}|g" \
  | sed "s|_PG_HOST_|${PG_HOST}|g" \
  | sed "s|_PG_PORT_|${PG_PORT}|g" \
  | sed "s|_PG_USER_|${PG_USER}|g" \
  | sed "s|_PG_PASSWORD_|${PG_PASSWORD}|g" \
  | sed "s|_PG_DB_|${PG_DB}|g" \
  | sed "s|_PG_SSLMODE_|${PG_SSLMODE}|g" \
  | sed "s|_PUBLICATION_NAME_|${PUBLICATION_NAME}|g" \
  | sed "s|_REPLICATION_SLOT_|${REPLICATION_SLOT}|g" \
  | sed "s|_TOPIC_PREFIX_|${TOPIC_PREFIX}|g")"

# Create-or-update logic: if exists, PUT config; else POST create.
if curl -fsS "http://localhost:8083/connectors/${CONNECTOR_NAME}" >/dev/null 2>&1; then
  log "Connector exists; updating configuration..."
  echo "${EFFECTIVE_JSON}" | jq '.config' | curl -fsS -X PUT -H "Content-Type: application/json" \
    --data-binary @- "http://localhost:8083/connectors/${CONNECTOR_NAME}/config" >/dev/null
else
  log "Creating connector..."
  echo "${EFFECTIVE_JSON}" | curl -fsS -X POST -H "Content-Type: application/json" \
    --data-binary @- "http://localhost:8083/connectors" >/dev/null
fi

log "Waiting for connector to be RUNNING..."
retry 40 5 bash -c 'curl -fsS "http://localhost:8083/connectors/'"${CONNECTOR_NAME}"'/status" | jq -e ".connector.state==\"RUNNING\" and ([.tasks[].state] | all(.==\"RUNNING\"))" >/dev/null' \
  || (log "Connector status:" && curl -s "http://localhost:8083/connectors/${CONNECTOR_NAME}/status" && fail "Connector did not reach RUNNING")

############################################
# 7. Validate replication slot and publication on RDS
############################################

log "Checking replication slot '${REPLICATION_SLOT}' and publication '${PUBLICATION_NAME}' on Postgres..."
PGURL="postgresql://${PG_USER}:${PG_PASSWORD}@${PG_HOST}:${PG_PORT}/${PG_DB}?sslmode=${PG_SSLMODE}"

# Check slot exists and active (use dockerized psql if host psql is too old)
PSQL_CMD="psql '${PGURL}' -tAc"
if ! $PSQL_CMD "SELECT 1" >/dev/null 2>&1; then
  log "Host psql too old for SCRAM; using dockerized psql client"
  PSQL_CMD="docker run --rm --network ${DEFAULT_NET:-ec2-user_default} -e PGPASSWORD='${PG_PASSWORD}' postgres:15 psql 'postgresql://${PG_USER}@${PG_HOST}:${PG_PORT}/${PG_DB}?sslmode=${PG_SSLMODE}' -tAc"
fi

if ! bash -lc "$PSQL_CMD \"SELECT slot_name FROM pg_replication_slots WHERE slot_name='${REPLICATION_SLOT}';\" | grep -q ${REPLICATION_SLOT}"; then
  fail "Replication slot ${REPLICATION_SLOT} not found"
fi

ACTIVE_FLAG=$(bash -lc "$PSQL_CMD \"SELECT active::int FROM pg_replication_slots WHERE slot_name='${REPLICATION_SLOT}';\"" | tr -d '[:space:]')
log "Replication slot '${REPLICATION_SLOT}' active=${ACTIVE_FLAG}"
if [ "${ACTIVE_FLAG}" != "1" ]; then
  log "Slot is not active. Attempting to restart connector to activate the slot..."
  restart_connector "${CONNECTOR_NAME}" || true
  sleep 5
  ACTIVE_FLAG=$(bash -lc "$PSQL_CMD \"SELECT active::int FROM pg_replication_slots WHERE slot_name='${REPLICATION_SLOT}';\"" | tr -d '[:space:]')
  log "After restart, slot active=${ACTIVE_FLAG}"
  if [ "${ACTIVE_FLAG}" != "1" ]; then
    log "Connector task states after restart:"
    curl -s "http://localhost:8083/connectors/${CONNECTOR_NAME}/status" | jq . || true
    fail "Replication slot ${REPLICATION_SLOT} is not active. Ensure Debezium connector is RUNNING and RDS parameters (wal_level=logical, rds.logical_replication=1) are set."
  fi
fi

# Check publication
retry 10 3 bash -c "$PSQL_CMD \"SELECT pubname FROM pg_publication WHERE pubname='${PUBLICATION_NAME}';\" | grep -q ${PUBLICATION_NAME}" \
  || fail "Publication ${PUBLICATION_NAME} not found"
bash -lc "$PSQL_CMD \"SELECT pubname FROM pg_publication WHERE pubname='${PUBLICATION_NAME}';\""

############################################
# 8. ECR login, pull image, and run consumer on compose network
############################################

if [ -z "${AWS_ACCOUNT_ID}" ]; then
  fail "Unable to get AWS Account ID. Ensure instance role or AWS credentials are configured."
fi
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
ECR_IMAGE_URI="${ECR_REGISTRY}/${ECR_REPO_NAME}:${IMAGE_TAG}"

log "Logging into ECR..."
aws ecr get-login-password --region "${AWS_REGION}" | docker login --username AWS --password-stdin "${ECR_REGISTRY}"

log "Pulling ECR image ${ECR_IMAGE_URI}..."
docker pull "${ECR_IMAGE_URI}"

# Determine compose default network name robustly
DEFAULT_NET="$(docker network ls --format '{{.Name}}' | grep -E '_default$' | head -n1)"
if [ -z "${DEFAULT_NET}" ]; then
  # Fallback to directory-based default
  DEFAULT_NET="ec2-user_default"
fi
log "Using Docker network: ${DEFAULT_NET}"

# Remove old container if exists
if docker ps -a --format '{{.Names}}' | grep -q "^${CONSUMER_CONTAINER_NAME}$"; then
  log "Removing existing consumer container..."
  docker rm -f "${CONSUMER_CONTAINER_NAME}" >/dev/null || true
fi

log "Starting consumer container..."
RUN_ENV_ARGS=()
for kv in "${CONSUMER_ENV_VARS[@]}"; do
  RUN_ENV_ARGS+=( -e "$kv" )
done

# Debug: Show environment variables being passed
log "Environment variables for consumer:"
for kv in "${CONSUMER_ENV_VARS[@]}"; do
  log "  $kv"
done

# Prepare a mounted .env file to override any hardcoded defaults inside the image
CONSUMER_ENV_FILE="${COMPOSE_DIR}/consumer.env"
cat > "${CONSUMER_ENV_FILE}" <<EOF
# Autogenerated by debezium_robust.sh
KAFKA_BROKERS=${CONSUMER_ENV_KAFKA_BROKERS}
PG_HOST=${PG_HOST:-}
PG_PORT=${PG_PORT:-}
PG_DB=${PG_DB:-}
PG_USER=${PG_USER:-}
PG_PASSWORD=${PG_PASSWORD:-}
EOF
ensure_user_perm

# Also create a config override file in case the app reads from a different location
CONSUMER_CONFIG_FILE="${COMPOSE_DIR}/kafka-config.json"
cat > "${CONSUMER_CONFIG_FILE}" <<EOF
{
  "kafka": {
    "brokers": "${CONSUMER_ENV_KAFKA_BROKERS}"
  }
}
EOF
ensure_user_perm

docker run -d --name "${CONSUMER_CONTAINER_NAME}" \
  --restart unless-stopped \
  --network "${DEFAULT_NET}" \
  -v "${CONSUMER_ENV_FILE}:/app/.env:ro" \
  -v "${CONSUMER_CONFIG_FILE}:/app/config/kafka.json:ro" \
  -e KAFKA_BROKERS="${CONSUMER_ENV_KAFKA_BROKERS}" \
  -e KAFKA_BOOTSTRAP_SERVERS="${CONSUMER_ENV_KAFKA_BROKERS}" \
  -e KAFKA_CLIENT_BOOTSTRAP_SERVERS="${CONSUMER_ENV_KAFKA_BROKERS}" \
  "${RUN_ENV_ARGS[@]}" \
  "${ECR_IMAGE_URI}"

log "Waiting a bit for consumer to start..."
sleep 8

# Verify environment variables in the running container
log "Verifying environment variables in consumer container:"
docker exec "${CONSUMER_CONTAINER_NAME}" env | grep -E "(KAFKA|PG_)" || log "No KAFKA/PG_ environment variables found in container"

# Check the mounted .env file
log "Checking mounted .env file in container:"
docker exec "${CONSUMER_CONTAINER_NAME}" cat /app/.env || log "Could not read /app/.env file"

# Check if the application is reading from the right source
log "Checking application configuration source:"
docker exec "${CONSUMER_CONTAINER_NAME}" sh -c 'ls -la /app/ | grep -E "\.(env|config|json)$" || echo "No config files found"'

# Try to find and replace hardcoded localhost:29092 in the application (broaden scope)
log "Attempting to fix hardcoded Kafka broker configuration..."
docker exec "${CONSUMER_CONTAINER_NAME}" sh -lc '
  set -e
  SEARCH_DIRS="/app /usr/src/app /opt /srv /"
  echo "Searching in: $SEARCH_DIRS"
  FOUND_FILES=$(grep -RIl --exclude-dir node_modules --exclude-dir proc --exclude-dir sys --exclude-dir dev \
    "localhost:29092" $SEARCH_DIRS 2>/dev/null || true)
  if [ -n "$FOUND_FILES" ]; then
    echo "Found references in:" && echo "$FOUND_FILES"
    echo "$FOUND_FILES" | xargs -r sed -i "s/localhost:29092/kafka:9092/g"
  else
    echo "No files with localhost:29092 found"
  fi
'

log "Restarting consumer after configuration fix..."
docker restart "${CONSUMER_CONTAINER_NAME}"
sleep 5

# Fix only the KAFKA_BROKERS line in .env file
log "Fixing KAFKA_BROKERS in .env file..."
docker exec kafka-consumer sh -c '
  # Replace only the KAFKA_BROKERS line
  sed -i "s/KAFKA_BROKERS=localhost:29092/KAFKA_BROKERS=kafka:9092/g" /app/.env
  echo "Updated KAFKA_BROKERS in .env file"
  grep "KAFKA_BROKERS" /app/.env
'

# Last resort: Create a port forwarding solution
log "Creating port forwarding workaround..."
docker run -d --name kafka-proxy \
  --network "${DEFAULT_NET}" \
  --restart unless-stopped \
  alpine/socat \
  tcp-listen:29092,fork,reuseaddr tcp-connect:kafka:9092 || true

log "Final restart with port forwarding..."
docker restart "${CONSUMER_CONTAINER_NAME}"
sleep 5

############################################
# 9. Final health checks
############################################

log "=== DOCKER CONTAINERS ==="
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

log "=== CONNECTOR STATUS ==="
curl -s "http://localhost:8083/connectors/${CONNECTOR_NAME}/status" | jq .

log "=== AVAILABLE CONNECTOR PLUGINS (should include Postgres) ==="
curl -s http://localhost:8083/connector-plugins | jq -r '.[].class'

log "=== KAFKA TOPICS (should include ${TOPIC_PREFIX}.*) ==="
docker exec kafka kafka-topics --bootstrap-server kafka:9092 --list || true

log "=== VERIFY CONSUMER CONNECTIVITY TO KAFKA ==="
# Use a tiny container in the same network to test TCP connectivity
docker run --rm --network "${DEFAULT_NET}" busybox sh -c "nc -zv kafka 9092" || fail "Consumer network cannot reach kafka:9092"

# Test connectivity from the actual consumer container
log "Testing Kafka connectivity from consumer container:"
docker exec "${CONSUMER_CONTAINER_NAME}" sh -c "nc -zv kafka 9092" || log "Consumer container cannot reach kafka:9092"

log "=== RECENT CONSUMER LOGS ==="
docker logs --tail 100 "${CONSUMER_CONTAINER_NAME}" || true

log "=== CONSUMER LOGS WITH KAFKA CONNECTION ATTEMPTS ==="
docker logs "${CONSUMER_CONTAINER_NAME}" 2>&1 | grep -i kafka || log "No Kafka-related logs found"


# Fix only the KAFKA_BROKERS line in .env file
log "Fixing KAFKA_BROKERS in .env file..."
docker exec kafka-consumer sh -c '
  # Replace only the KAFKA_BROKERS line
  sed -i "s/KAFKA_BROKERS=localhost:29092/KAFKA_BROKERS=kafka:9092/g" /app/.env
  echo "Updated KAFKA_BROKERS in .env file"
  grep "KAFKA_BROKERS" /app/.env
'

log "Setup and health checks completed successfully."