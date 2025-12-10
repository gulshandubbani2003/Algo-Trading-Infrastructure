#!/bin/bash
set -euo pipefail

# Automated PostgreSQL Database Restoration Script
# No user interaction required - uses .env file credentials

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKUP_FILE="${ROOT_DIR}/client_backup.dump"

echo "🗄  Automated PostgreSQL Database Backup & Restoration"
echo "======================================================"

# Create database backup
echo "💾 Creating database backup..."
echo "   Source: postgres@database-1.cta4myoqu1lm.ap-south-1.rds.amazonaws.com"
echo "   Destination: $BACKUP_FILE"

PGPASSWORD="admin_123" pg_dump -U postgres -h database-1.cta4myoqu1lm.ap-south-1.rds.amazonaws.com -p 5432 -d postgres -F c -f "$BACKUP_FILE"

if [ -f "$BACKUP_FILE" ]; then
    echo "✅ Backup created successfully"
    echo "📊 Backup size: $(du -h "$BACKUP_FILE" | cut -f1)"
else
    echo "❌ Backup creation failed!"
    exit 1
fi

echo "⏳ Waiting 60 seconds before proceeding with restoration..."
sleep 60

echo
echo "🗄  Starting Database Restoration"
echo "============================================="

# Load environment variables from .env file
if [ -f "${ROOT_DIR}/.env" ]; then
    echo "📋 Loading environment variables from .env file..."
    set -a
    . "${ROOT_DIR}/.env"
    set +a
    echo "✅ Environment variables loaded"
else
    echo "❌ .env file not found! Creating default .env file..."
    cat > "${ROOT_DIR}/.env" << 'EOF'
# Database Configuration
PG_HOST=database-4.c30cu0u044vi.ap-south-1.rds.amazonaws.com
PG_PORT=5432
PG_DB=postgres
PG_USER=postgres
PG_PASSWORD=Admin_1
EOF
    echo "✅ Default .env file created. Please update with your actual credentials."
    exit 1
fi

# Check if backup file exists
if [ ! -f "$BACKUP_FILE" ]; then
    echo "❌ Backup file not found: $BACKUP_FILE"
    exit 1
fi

echo "📁 Backup file: $BACKUP_FILE"
echo "📊 Backup size: $(du -h "$BACKUP_FILE" | cut -f1)"

# Validate required environment variables
if [ -z "${PG_HOST:-}" ] || [ -z "${PG_DB:-}" ] || [ -z "${PG_USER:-}" ] || [ -z "${PG_PASSWORD:-}" ]; then
    echo "❌ Missing required database credentials in .env file"
    echo "Required: PG_HOST, PG_DB, PG_USER, PG_PASSWORD"
    exit 1
fi

# Set default port if not provided
PG_PORT="${PG_PORT:-5432}"

echo "🔗 Connecting to: $PG_USER@$PG_HOST:$PG_PORT/$PG_DB"

# Test database connection
echo "🔍 Testing database connection..."
if PGPASSWORD="$PG_PASSWORD" psql -h "$PG_HOST" -p "$PG_PORT" -U "$PG_USER" -d "$PG_DB" -c "SELECT version();" >/dev/null 2>&1; then
    echo "✅ Database connection successful"
else
    echo "❌ Cannot connect to database. Check your credentials in .env file"
    exit 1
fi


# Restore the database
echo "🔄 Restoring database from backup..."
echo "   Source: $BACKUP_FILE"
echo "   Target: $PG_DB@$PG_HOST"

# Run pg_restore with logs visible, but ignore exit code for ownership warnings
PGPASSWORD="$PG_PASSWORD" pg_restore -h "$PG_HOST" -p "$PG_PORT" -U "$PG_USER" -d "$PG_DB" --verbose --clean --if-exists "$BACKUP_FILE" || true

# Verify restoration
echo "🔍 Verifying restoration..."
TABLE_COUNT=$(PGPASSWORD="$PG_PASSWORD" psql -h "$PG_HOST" -p "$PG_PORT" -U "$PG_USER" -d "$PG_DB" -t -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'public';" 2>/dev/null | tr -d ' ')

if [ -n "$TABLE_COUNT" ] && [ "$TABLE_COUNT" -gt 0 ]; then
    echo "✅ Database restoration completed successfully!"
    echo "   Tables restored: $TABLE_COUNT"
else
    echo "❌ Database restoration failed - no tables found!"
    exit 1
fi

echo
echo "🎉 Database restoration completed!"
echo "   Database: $PG_DB"
echo "   Host: $PG_HOST"
echo "   Tables: $TABLE_COUNT"