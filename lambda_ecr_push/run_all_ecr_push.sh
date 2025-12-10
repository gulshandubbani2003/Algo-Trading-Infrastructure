#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

if [ ! -f ./.env ]; then
  echo "[ERROR] .env not found in $SCRIPT_DIR. Please create it first." >&2
  exit 1
fi

# Load environment variables first
echo "Loading environment variables from .env..."
set -o allexport
# Fix line endings and source the file
eval "$(sed 's/\r$//' ./.env)"
set +o allexport

# Fix line endings and make scripts executable
echo "Fixing line endings for individual ECR push scripts..."
sed -i 's/\r$//' prompt-lambda-ecr.sh
# sed -i 's/\r$//' order-execution-ecr.sh  # COMMENTED OUT - not needed
sed -i 's/\r$//' condition-validator-ecr.sh
sed -i 's/\r$//' logs-manager-ecr.sh
sed -i 's/\r$//' indicator-backtesting-ecr.sh
sed -i 's/\r$//' trade-execution-ecr.sh
sed -i 's/\r$//' cronjob-ecr.sh

chmod +x prompt-lambda-ecr.sh \
           condition-validator-ecr.sh \
           logs-manager-ecr.sh \
           indicator-backtesting-ecr.sh \
           trade-execution-ecr.sh \
           cronjob-ecr.sh || true
           # order-execution-ecr.sh  # COMMENTED OUT - not needed

scripts=(
  "prompt-lambda-ecr.sh"
  # "order-execution-ecr.sh"  # COMMENTED OUT - not needed
  "condition-validator-ecr.sh"
  "logs-manager-ecr.sh"
  "indicator-backtesting-ecr.sh"
  "trade-execution-ecr.sh"
  "cronjob-ecr.sh"
)

for s in "${scripts[@]}"; do
  echo "\n===== Running $s ====="
  "./$s"
  echo "===== Completed $s =====\n"
done

echo "All ECR push scripts executed successfully."