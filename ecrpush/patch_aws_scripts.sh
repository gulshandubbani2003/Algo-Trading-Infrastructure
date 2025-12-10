#!/bin/bash

# Function to patch a script to preserve AWS_ACCOUNT_ID from parent
patch_script() {
    local script="$1"
    echo "Patching $script..."
    
    # Create backup
    cp "$script" "$script.pre_patch_backup"
    
    # Create temporary file with the fix
    cat > temp_patch << 'INNER_EOF'
#!/bin/bash
set -e

# Store the AWS_ACCOUNT_ID from parent script (if any) before loading local .env
PARENT_AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-}"

# Load ecrpush/.env so values are centralized
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
if [ -f "$SCRIPT_DIR/.env" ]; then
  set -a
  . "$SCRIPT_DIR/.env"
  set +a
fi

# If parent script provided AWS_ACCOUNT_ID, restore it (don't let .env override it)
if [ -n "$PARENT_AWS_ACCOUNT_ID" ]; then
  AWS_ACCOUNT_ID="$PARENT_AWS_ACCOUNT_ID"
  echo "ℹ️  Using AWS_ACCOUNT_ID from parent script: $AWS_ACCOUNT_ID"
fi

INNER_EOF
    
    # Skip the original shebang and env loading sections, then append the rest
    tail -n +1 "$script" | sed '/^# Load ecrpush/,/^fi$/d' | sed '1,3d' > temp_rest
    
    # Combine the new header with the rest of the script
    cat temp_patch temp_rest > "$script"
    chmod +x "$script"
    
    # Clean up
    rm temp_patch temp_rest
    
    echo "✅ $script patched successfully"
}

# Apply to all scripts except Position_manager.sh (already fixed)
for script in backend_node.sh fast_api.sh order_execution.sh postgres.sh Tusta-Indicator-System-New.sh; do
    if [ -f "$script" ]; then
        patch_script "$script"
    fi
done

echo "🎉 All scripts patched!"
