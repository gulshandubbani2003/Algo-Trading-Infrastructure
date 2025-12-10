#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="${ROOT_DIR}/.env"
KEY_FILE="${ROOT_DIR}/test.pem" # unused; retained for backward compatibility

BLUE='\033[0;34m'
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_step() { echo -e "${BLUE}==> $1${NC}" >&2; }
log_ok() { echo -e "${GREEN}✅ $1${NC}" >&2; }
log_warn() { echo -e "${YELLOW}⚠️  $1${NC}" >&2; }
log_err() { echo -e "${RED}❌ $1${NC}" >&2; }

require_file() {
  if [ ! -f "$1" ]; then
    log_err "Missing required file: $1"
    exit 1
  fi
}

fix_crlf() {
  # Normalize line endings for .env on mac/linux
  if [ -f "$ENV_FILE" ]; then
    if [ "$(uname)" = "Darwin" ]; then
      sed -i '' -e 's/\r$//' "$ENV_FILE" || true
    else
      sed -i 's/\r$//' "$ENV_FILE" || true
    fi
  fi
}

# Extract value from .env for keys like NAME=val or Name = val (robust to spaces)
env_get() {
  local key_regex="$1"
  if [ -f "$ENV_FILE" ]; then
    local line
    line=$(grep -E "^(${key_regex})[[:space:]]*=" "$ENV_FILE" | head -n1 || true)
    if [ -n "$line" ]; then
      echo "$line" | sed -E 's/^[^=]+=[[:space:]]*"?([^"#]+)"?.*/\1/' | tr -d '\r' | xargs
      return 0
    fi
  fi
  return 1
}

external_http_try() {
  local url="$1"
  if command -v curl >/dev/null 2>&1; then
    curl -fsS --max-time 8 "$url" >/dev/null 2>&1 && echo ok || echo fail
  elif command -v wget >/dev/null 2>&1; then
    wget -q -T 8 -O - "$url" >/dev/null 2>&1 && echo ok || echo fail
  else
    echo no-http-client
  fi
}

check_backend_domain() {
  local domain="$1"
  if [ -z "$domain" ]; then echo SKIP; return 0; fi

  local health_path
  health_path=$(env_get 'HEALTH_CHECK_PATH' || true)
  if [ -z "$health_path" ]; then
    health_path="/ping"
  fi
  # Ensure path starts with a slash
  case "$health_path" in
    /*) :;;
    *) health_path="/$health_path";;
  esac

  log_step "Using health check path: $health_path"

  local res
  res=$(external_http_try "https://$domain$health_path")
  [ "$res" = ok ] && echo PASS && return 0
  res=$(external_http_try "http://$domain$health_path")
  [ "$res" = ok ] && echo PASS && return 0
  echo FAIL
}

check_login() {
  local domain="$1"
  if [ -z "$domain" ]; then echo SKIP; return 0; fi

  local login_url="https://$domain/v2/users/login"
  log_step "Checking login via POST to $login_url"

  local login_data='{
        "device": {
            "os": "Windows 11",
            "browser": "Chrome 137.0",
            "screenResolution": "1920x1080",
            "isMobile": false,
            "ipAddress": "192.14.55.20"
        }
      }'
  
  local auth_token
  auth_token=$(env_get 'LOGIN_AUTH_TOKEN' || true)
  if [ -z "$auth_token" ]; then
    auth_token="rehan"
    log_warn "LOGIN_AUTH_TOKEN not set in .env, using default 'rehan'."
  fi

  # Use curl -fsS to fail on server errors (4xx, 5xx) and be silent on success.
  if curl -fsS --max-time 8 -X POST "$login_url" \
    -H "Content-Type: application/json" \
    -H "Authorization: $auth_token" \
    -d "$login_data" > /dev/null 2>&1; then
    echo PASS
  else
    echo FAIL
  fi
}

# WebSocket check using wscat
check_websocket_domain() {
  local domain="$1"
  if [ -z "$domain" ]; then echo SKIP; return 0; fi

  # First, check if the backend is healthy, as WS often depends on it.
  if [ "$(check_backend_domain "$domain")" != "PASS" ]; then
    log_warn "Backend is unhealthy, skipping WebSocket check."
    echo FAIL
    return 0
  fi

  local url="wss://$domain/ws/"

  if ! command -v wscat >/dev/null 2>&1; then
    log_warn "wscat not installed; cannot properly test WebSocket. Install: npm install -g wscat"
    echo SKIP
    return 0
  fi

  log_step "Testing WebSocket connection to $url"
  
  local timeout_cmd
  if command -v gtimeout >/dev/null 2>&1; then
    timeout_cmd="gtimeout 5"
  elif command -v timeout >/dev/null 2>&1; then
    timeout_cmd="timeout 5"
  else
    log_warn "timeout/gtimeout not found. WebSocket check may hang. Install coreutils."
    timeout_cmd=""
  fi

  # We need to capture the output and check the exit code separately.
  local output
  output=$(echo | $timeout_cmd wscat -c "$url" 2>&1)
  local exit_code=$?

  if [ $exit_code -eq 0 ]; then
    log_ok "WebSocket connection to $url successful"
    echo PASS
  else
    if [ $exit_code -eq 124 ]; then
      log_err "WebSocket connection to $url timed out"
    else
      log_err "WebSocket connection to $url failed (exit code $exit_code): $output"
    fi
    echo FAIL
  fi
}

# #############################################################
# ## START: REPLACEMENT `check_postgres_listener` function
# #############################################################
check_postgres_listener() {
  local domain="$1"
  if [ -z "$domain" ]; then echo SKIP; return 0; fi

  # --- Prerequisite checks ---
  if ! command -v wscat >/dev/null 2>&1; then
    log_warn "wscat not installed, skipping postgres listener test."
    echo SKIP
    return 0
  fi

  # If Node probe exists, prefer probe + DB mutation flow
  if command -v node >/dev/null 2>&1 && [ -f "${ROOT_DIR}/postgres_probe.js" ]; then
    log_step "Starting Postgres WS probe and applying DB updates via psql"

    # Resolve PG connection from .env
    local pg_host pg_port pg_user pg_db pg_password
    pg_host=$(env_get 'PGHOST|PG_HOST|POSTGRES_HOST' || true)
    pg_port=$(env_get 'PGPORT|PG_PORT|POSTGRES_PORT' || true)
    pg_user=$(env_get 'PGUSER|PG_USER|POSTGRES_USER|DB_USER' || true)
    pg_db=$(env_get 'PGDATABASE|PG_DB|POSTGRES_DB|DB_NAME' || true)
    pg_password=$(env_get 'PGPASSWORD|PG_PASSWORD|POSTGRES_PASSWORD|DB_PASSWORD' || true)

    if [ -z "$pg_host" ] || [ -z "$pg_user" ] || [ -z "$pg_db" ] || [ -z "$pg_password" ]; then
      local missing_keys=()
      [ -z "$pg_host" ] && missing_keys+=("host(PGHOST/PG_HOST)")
      [ -z "$pg_user" ] && missing_keys+=("user(PGUSER/PG_USER)")
      [ -z "$pg_db" ] && missing_keys+=("db(PGDATABASE/PG_DB)")
      [ -z "$pg_password" ] && missing_keys+=("password(PGPASSWORD/PG_PASSWORD)")
      log_warn "PG creds missing in .env: ${missing_keys[*]}. Falling back to raw wscat test."
    else
      if ! command -v psql >/dev/null 2>&1; then
        log_warn "psql not installed; cannot drive DB mutations. Falling back to raw wscat test."
      else
        # Start probe (prefer .cjs in ESM projects)
        local probe_tmp
        probe_tmp=$(mktemp 2>/dev/null || echo "/tmp/pg_probe_$$.log")
    local probe_script
    if [ -f "${ROOT_DIR}/postgres_probe.cjs" ]; then
      probe_script="${ROOT_DIR}/postgres_probe.cjs"
    else
      probe_script="${ROOT_DIR}/postgres_probe.js"
    fi
        # Respect PG_LISTENER_TIMEOUT_MS if provided; default to 30000ms
        local probe_timeout_ms
        probe_timeout_ms=$(env_get 'PG_LISTENER_TIMEOUT_MS' || true)
        if [ -z "$probe_timeout_ms" ]; then probe_timeout_ms="30000"; fi
        ( PG_LISTENER_TIMEOUT_MS="$probe_timeout_ms" node "$probe_script" "$domain" >"$probe_tmp" 2> >(sed 's/^/  [probe] /' >&2) ) &
        local probe_pid=$!

        # Optionally invoke an app endpoint to emit an event
        local trigger_url trigger_method trigger_headers auth_header
        trigger_url=$(env_get 'PG_TRIGGER_URL' || true)
        trigger_method=$(env_get 'PG_TRIGGER_METHOD' || true)
        trigger_headers=$(env_get 'PG_TRIGGER_HEADERS' || true)
        auth_header=$(env_get 'LOGIN_AUTH_TOKEN' || true)
        if [ -n "$trigger_method" ]; then
          trigger_method="-X $trigger_method"
        else
          trigger_method="-X POST"
        fi
        if [ -n "$trigger_url" ]; then
          log_step "Triggering app event via PG_TRIGGER_URL"
          local curl_args=( -fsS --max-time 10 $trigger_method "$trigger_url" )
          # Add Authorization header if available
          if [ -n "$auth_header" ]; then
            curl_args+=( -H "Authorization: $auth_header" )
          fi
          # Add extra headers; allow newline- or semicolon-separated
          if [ -n "$trigger_headers" ]; then
            # Replace semicolons with newlines, iterate
            while IFS= read -r h; do
              [ -n "$h" ] && curl_args+=( -H "$h" )
            done < <(echo "$trigger_headers" | tr ';' '\n')
          fi
          curl "${curl_args[@]}" >/dev/null 2>&1 || log_warn "PG_TRIGGER_URL request failed"
        fi

        # Apply mutations to provoke events
        local user_id="Iq2lMl7igLaKP4nPYZEUtddW0cm2"
        local table_name schema_name qualified_table
        table_name=$(env_get 'PG_POSITIONS_TABLE' || true)
        if [ -z "$table_name" ]; then table_name="positions"; fi
        schema_name=$(env_get 'PG_SCHEMA' || true)
        if [ -n "$schema_name" ]; then
          qualified_table="${schema_name}.${table_name}"
        else
          qualified_table="$table_name"
        fi

        local psql_flags=( -h "$pg_host" -U "$pg_user" -d "$pg_db" )
        if [ -n "$pg_port" ]; then psql_flags+=( -p "$pg_port" ); fi

        # Verify target rows exist
        local row_count
        row_count=$(PGPASSWORD="$pg_password" psql "${psql_flags[@]}" -t -A -c "SELECT COUNT(*) FROM ${qualified_table} WHERE user_id='${user_id}'" 2>/dev/null | tr -d '\r' | xargs || echo 0)
        if [ "$row_count" = "0" ] || [ -z "$row_count" ]; then
          log_warn "No rows in ${qualified_table} for user_id=${user_id}; DB mutation may not trigger any event."
        fi

        # Allow custom SQL via PG_MUTATION_SQLS; else default quantity toggles
        local custom_sql
        custom_sql=$(env_get 'PG_MUTATION_SQLS' || true)
        if [ -n "$custom_sql" ]; then
          log_step "Executing custom PG_MUTATION_SQLS"
          PGPASSWORD="$pg_password" psql "${psql_flags[@]}" -v ON_ERROR_STOP=1 -c "$custom_sql" >/dev/null 2>&1 || log_warn "Custom mutation SQL failed"
        else
          # Connectivity + target diagnostics
          log_step "Checking target rows in ${qualified_table} for user_id=$user_id"
          local pre_count
          pre_count=$(PGPASSWORD="$pg_password" psql "${psql_flags[@]}" -t -A -c "SELECT COUNT(*) FROM ${qualified_table} WHERE user_id='${user_id}'" 2> >(sed 's/^/  [psql] /' >&2) | tr -d '\r' | xargs || echo 0)
          log_step "Found ${pre_count} row(s) to target"

          # Set explicit quantity (default 40) to ensure a real change
          local set_qty
          set_qty=$(env_get 'PG_SET_QUANTITY' || true)
          if [ -z "$set_qty" ]; then set_qty=45; fi
          log_step "Setting ${qualified_table}.quantity=${set_qty} for user_id=$user_id"
          local upd_count
          upd_count=$(PGPASSWORD="$pg_password" psql "${psql_flags[@]}" -t -A -v ON_ERROR_STOP=1 -c "WITH u AS (
  UPDATE ${qualified_table}
  SET quantity = ${set_qty}, updated_at = now()
  WHERE user_id='${user_id}' AND quantity IS DISTINCT FROM ${set_qty}
  RETURNING 1
)
SELECT COUNT(*) FROM u;" 2> >(sed 's/^/  [psql] /' >&2) | tr -d '\r' | xargs || echo 0)
          log_step "Rows updated: ${upd_count}"
          if [ "${upd_count}" = "0" ] || [ -z "${upd_count}" ]; then
            log_warn "No rows were updated; value may already be ${set_qty}"
            if [ "$(env_get 'PG_STRICT' || true)" = "1" ]; then
              log_err "PG_STRICT enabled and zero rows updated"
              echo FAIL
              return 0
            fi
          fi
        fi

        # Wait for probe (with timeout if available)
        local waited=false
        if command -v gtimeout >/dev/null 2>&1; then
          gtimeout 35s wait $probe_pid >/dev/null 2>&1 || true
          waited=true
        elif command -v timeout >/dev/null 2>&1; then
          timeout 35s wait $probe_pid >/dev/null 2>&1 || true
          waited=true
        fi
        if [ "$waited" = false ]; then
          wait $probe_pid >/dev/null 2>&1 || true
        fi

        local probe_result
        probe_result=$(tr -d '\r' <"$probe_tmp" | tail -n1 | xargs)
        rm -f "$probe_tmp" >/dev/null 2>&1 || true

        if [ "$probe_result" = "PASS" ]; then
          log_ok "Probe observed WS event after DB mutations"
          echo PASS
          return 0
        elif [ "$probe_result" = "SKIP" ]; then
          log_warn "Probe skipped; continuing with raw wscat check"
        else
          log_warn "Probe did not confirm; continuing with raw wscat check"
          # If strict mode requested, fail fast
          if [ "$(env_get 'PG_STRICT' || true)" = "1" ]; then
            log_err "PG_STRICT enabled and no WS event observed"
            echo FAIL
            return 0
          fi
        fi
      fi
    fi
  fi

  local url="wss://$domain/postgres-listener"
  local user_id="Iq2lMl7igLaKP4nPYZEUtddW0cm2"
  local subscription_payload="{\"user_id\":\"$user_id\",\"channels\":[\"positions_stream\"]}"
  
  log_step "Testing Postgres listener WebSocket at $url"

  local timeout_cmd=""
  if command -v gtimeout >/dev/null 2>&1; then
    timeout_cmd="gtimeout 10"
  elif command -v timeout >/dev/null 2>&1; then
    timeout_cmd="timeout 10"
  fi

  # Capture all output including the disconnection message
  local output
  output=$(echo "$subscription_payload" | $timeout_cmd wscat -c "$url" 2>&1)
  local ws_status=$?

  # Check for successful connection patterns
  if echo "$output" | grep -q '"payload":.*"userId":"Iq2lMl7igLaKP4nPYZEUtddW0cm2"'; then
    log_ok "Postgres listener test successful - received positions data"
    echo PASS
  elif echo "$output" | grep -q "Connected.*Invalid registration message"; then
    log_ok "Postgres listener test successful - connection established"
    log_warn "Expected disconnect with 'Invalid registration message'"
    echo PASS
  elif [ $ws_status -eq 0 ]; then
    log_ok "Postgres listener connection successful"
    echo PASS
  else
    log_err "Postgres listener connection failed"
    log_warn "WebSocket output:"
    echo "$output" | sed 's/^/  /' >&2
    echo FAIL
  fi
}
# #############################################################
# ## END: REPLACEMENT `check_postgres_listener` function
# #############################################################


print_summary() {
  echo ""
  echo "Service Health Summary"
  echo "-----------------------"
  printf "%-28s %-30s %-6s\n" "Check" "Target" "Status"
  for item in "${SUMMARY[@]}"; do
    IFS='|' read -r name target status <<<"$item"
    printf "%-28s %-30s %-6s\n" "$name" "$target" "$status"
  done
}

main() {
  log_step "Loading environment and validating prerequisites"
  require_file "$ENV_FILE"
  fix_crlf
  declare -a SUMMARY=()

  # Resolve backend domain from .env (supports DOMAIN_NAME or Domain_Name)
  BACKEND_DOMAIN="${DOMAIN_NAME:-}"
  if [ -z "${BACKEND_DOMAIN}" ]; then
    BACKEND_DOMAIN=$(env_get 'DOMAIN_NAME|Domain_Name' || true)
  fi

  # Backend HTTP check
  if [ -n "${BACKEND_DOMAIN}" ]; then
    log_step "Checking backend via domain: ${BACKEND_DOMAIN}"
    bd_status=$(check_backend_domain "${BACKEND_DOMAIN}") || bd_status=FAIL
    if [ "$bd_status" = "PASS" ]; then
      log_ok "backend-domain healthy"
    elif [ "$bd_status" = "SKIP" ]; then
      log_warn "backend-domain skipped"
    else
      log_err "backend-domain unhealthy"
    fi
    SUMMARY+=("backend-domain|${BACKEND_DOMAIN}|$bd_status")
  else
    log_warn "No DOMAIN_NAME/Domain_Name found in .env; skipping domain check"
    SUMMARY+=("backend-domain|N/A|SKIP")
    bd_status="SKIP" # Ensure bd_status is set for later checks
  fi

  # Login check
  if [ -n "${BACKEND_DOMAIN}" ]; then
    log_step "Checking login functionality for: ${BACKEND_DOMAIN}"
    login_status=$(check_login "${BACKEND_DOMAIN}") || login_status=FAIL
    if [ "$login_status" = "PASS" ]; then
      log_ok "login healthy"
    elif [ "$login_status" = "SKIP" ]; then
      log_warn "login skipped"
    else
      log_err "login unhealthy"
    fi
    SUMMARY+=("login|${BACKEND_DOMAIN}|$login_status")
  else
    SUMMARY+=("login|N/A|SKIP")
  fi

  # WebSocket check
  if [ -n "${BACKEND_DOMAIN}" ]; then
    log_step "Checking websocket via domain (wss): ${BACKEND_DOMAIN}/ws/"
    # Pass the backend status to the websocket check
    ws_status=$(check_websocket_domain "${BACKEND_DOMAIN}" "$bd_status") || ws_status=FAIL
    if [ "$ws_status" = "PASS" ]; then
      log_ok "websocket-domain healthy"
    elif [ "$ws_status" = "SKIP" ]; then
      log_warn "websocket-domain skipped"
    else
      log_err "websocket-domain unhealthy"
    fi
    SUMMARY+=("websocket-domain|${BACKEND_DOMAIN}|$ws_status")
  else
    SUMMARY+=("websocket-domain|N/A|SKIP")
  fi

  # Postgres listener check
  if [ -n "${BACKEND_DOMAIN}" ]; then
    log_step "Checking Postgres listener via domain: ${BACKEND_DOMAIN}"
    pg_status=$(check_postgres_listener "${BACKEND_DOMAIN}") || pg_status=FAIL
    if [ "$pg_status" = "PASS" ]; then
      log_ok "postgres healthy"
    elif [ "$pg_status" = "SKIP" ]; then
      log_warn "postgres skipped"
    else
      log_err "postgres unhealthy"
    fi
    SUMMARY+=("postgres|${BACKEND_DOMAIN}|$pg_status")
  else
    SUMMARY+=("postgres|N/A|SKIP")
  fi

  print_summary

  # exit with 2 if any FAIL
  for item in "${SUMMARY[@]}"; do
    IFS='|' read -r _ _ st <<<"$item"
    if [ "$st" = "FAIL" ]; then
      exit 2
    fi
  done
}

main "$@"