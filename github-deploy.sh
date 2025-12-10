#!/bin/bash

# ============================================================================
# Multi-Repo Deployment Automation Script (All-in-One)
# ============================================================================
# This script automatically sets up the environment and triggers deployments
# for all repos using workflow_dispatch with environment selection.
# Uses JSON config approach (no branches needed).
#
# Usage: ./github-deploy.sh <environment>
# Example: ./github-deploy.sh smc
#          ./github-deploy.sh tradesmart
#          ./github-deploy.sh tradebulls
# ============================================================================

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# GitHub configuration
GITHUB_USER="${GITHUB_USER:-your-github-username}"
# GITHUB_TOKEN must be provided via environment variable
if [ -z "${GITHUB_TOKEN:-}" ]; then
    echo "Error: GITHUB_TOKEN environment variable is required"
    echo "Please set it before running this script: export GITHUB_TOKEN=your_token"
    exit 1
fi
export GITHUB_TOKEN="${GITHUB_TOKEN}"

# List of repositories (customize as needed)
# These should be updated to match your actual repository names
REPOS=(
    "${REPO_PREFIX:-}Indicator-System-New"
    "${REPO_PREFIX:-}postgres-listeners"
    "${REPO_PREFIX:-}Backend-Node"
    "${REPO_PREFIX:-}Backend-Fastapi"
    "${REPO_PREFIX:-}Order-Manager"
    "${REPO_PREFIX:-}LTP-Websocket"
    "${REPO_PREFIX:-}Position-Manager-Microservices"
    "Logs-Refactoring"
)

# Valid environments
VALID_ENVS=("smc" "tradesmart" "tradebulls" "devclients")

# ============================================================================
# Setup Functions
# ============================================================================

# Function to detect OS
detect_os() {
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        if [ -f /etc/redhat-release ]; then
            echo "rhel"
        elif [ -f /etc/debian_version ]; then
            echo "debian"
        else
            echo "linux"
        fi
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        echo "macos"
    else
        echo "unknown"
    fi
}

# Check if sudo is available
has_sudo() {
    if command -v sudo &> /dev/null && sudo -n true 2>/dev/null; then
        return 0
    elif [ "$EUID" -eq 0 ]; then
        return 0  # Already root
    else
        return 1
    fi
}

# Install GitHub CLI
install_gh_cli() {
    local os=$(detect_os)
    local SUDO_CMD=""
    
    if has_sudo; then
        SUDO_CMD="sudo"
    elif [ "$EUID" -eq 0 ]; then
        SUDO_CMD=""
    else
        SUDO_CMD=""
    fi
    
    print_info "Installing GitHub CLI..."
    
    if [ "$os" == "rhel" ] || [ "$os" == "linux" ]; then
        # RHEL/CentOS/Amazon Linux
        if command -v yum &> /dev/null; then
            $SUDO_CMD yum install -y curl 2>/dev/null || curl --version &>/dev/null || true
            # Try repo method first
            if curl -fsSL https://cli.github.com/packages/rpm/shorthand/go 2>/dev/null | $SUDO_CMD tee /etc/yum.repos.d/github-cli.repo > /dev/null 2>&1; then
                $SUDO_CMD yum install -y gh 2>/dev/null && return 0
            fi
            # Fallback: Download RPM directly (for Amazon Linux 2023)
            local arch=$(uname -m)
            if [ "$arch" == "aarch64" ] || [ "$arch" == "arm64" ]; then
                arch="arm64"
            else
                arch="amd64"
            fi
            local gh_version=$(curl -s https://api.github.com/repos/cli/cli/releases/latest | grep -oP '"tag_name": "\K[^"]*' | head -1)
            if [ -n "$gh_version" ]; then
                local rpm_url="https://github.com/cli/cli/releases/download/${gh_version}/gh_${gh_version#v}linux${arch}.rpm"
                if curl -fsSL "$rpm_url" -o /tmp/gh.rpm 2>/dev/null; then
                    if $SUDO_CMD yum install -y /tmp/gh.rpm 2>/dev/null; then
                        rm -f /tmp/gh.rpm
                        return 0
                    fi
                    rm -f /tmp/gh.rpm
                fi
            fi
            return 1
        elif command -v dnf &> /dev/null; then
            $SUDO_CMD dnf install -y curl 2>/dev/null || curl --version &>/dev/null || true
            # Try repo method first
            if curl -fsSL https://cli.github.com/packages/rpm/shorthand/go 2>/dev/null | $SUDO_CMD tee /etc/yum.repos.d/github-cli.repo > /dev/null 2>&1; then
                $SUDO_CMD dnf install -y gh 2>/dev/null && return 0
            fi
            # Fallback: Download RPM directly
            local arch=$(uname -m)
            if [ "$arch" == "aarch64" ] || [ "$arch" == "arm64" ]; then
                arch="arm64"
            else
                arch="amd64"
            fi
            local gh_version=$(curl -s https://api.github.com/repos/cli/cli/releases/latest | grep -oP '"tag_name": "\K[^"]*' | head -1)
            if [ -n "$gh_version" ]; then
                local rpm_url="https://github.com/cli/cli/releases/download/${gh_version}/gh_${gh_version#v}linux${arch}.rpm"
                if curl -fsSL "$rpm_url" -o /tmp/gh.rpm 2>/dev/null; then
                    if $SUDO_CMD dnf install -y /tmp/gh.rpm 2>/dev/null; then
                        rm -f /tmp/gh.rpm
                        return 0
                    fi
                    rm -f /tmp/gh.rpm
                fi
            fi
            return 1
        else
            print_error "Package manager (yum/dnf) not found"
            return 1
        fi
    elif [ "$os" == "debian" ]; then
        # Debian/Ubuntu
        curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | $SUDO_CMD dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg 2>/dev/null
        $SUDO_CMD chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg
        echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | $SUDO_CMD tee /etc/apt/sources.list.d/github-cli.list > /dev/null
        $SUDO_CMD apt update
        $SUDO_CMD apt install -y gh
    elif [ "$os" == "macos" ]; then
        if command -v brew &> /dev/null; then
            brew install gh
        else
            print_error "Please install Homebrew first: https://brew.sh/"
            return 1
        fi
    else
        print_error "Unsupported OS. Please install GitHub CLI manually: https://cli.github.com/"
        return 1
    fi
}

# Install curl
install_curl() {
    local os=$(detect_os)
    local SUDO_CMD=""
    
    if has_sudo; then
        SUDO_CMD="sudo"
    elif [ "$EUID" -eq 0 ]; then
        SUDO_CMD=""
    else
        SUDO_CMD=""
    fi
    
    print_info "Installing curl..."
    
    if [ "$os" == "rhel" ] || [ "$os" == "linux" ]; then
        if command -v yum &> /dev/null; then
            $SUDO_CMD yum install -y curl
        elif command -v dnf &> /dev/null; then
            $SUDO_CMD dnf install -y curl
        else
            print_error "Package manager (yum/dnf) not found"
            return 1
        fi
    elif [ "$os" == "debian" ]; then
        $SUDO_CMD apt update
        $SUDO_CMD apt install -y curl
    elif [ "$os" == "macos" ]; then
        if command -v brew &> /dev/null; then
            brew install curl
        else
            print_error "Please install Homebrew first: https://brew.sh/"
            return 1
        fi
    fi
}

# Auto-setup environment (check and install dependencies)
auto_setup() {
    # Temporarily disable exit on error for setup
    set +e
    
    print_header "Auto Setup & Installation"
    echo ""
    
    # Check and install GitHub CLI
    if command -v gh &> /dev/null; then
        print_success "GitHub CLI (gh) is installed"
    else
        print_warning "GitHub CLI not found - installing..."
        # Temporarily disable exit on error for installation
        set +e
        if install_gh_cli; then
            print_success "GitHub CLI installed successfully"
        else
            # Check again if it was actually installed (sometimes return code is wrong)
            if command -v gh &> /dev/null; then
                print_success "GitHub CLI installed successfully"
            else
                print_warning "GitHub CLI installation failed (optional, will use API method)"
            fi
        fi
        set -e
    fi
    
    echo ""
    
    # Check and install curl (required)
    if command -v curl &> /dev/null; then
        print_success "curl is installed"
    else
        print_warning "curl not found - installing..."
        if install_curl; then
            print_success "curl installed successfully"
        else
            print_error "Failed to install curl (required)"
            set -e
            exit 1
        fi
    fi
    
    echo ""
    
    # Set GitHub token
    export GITHUB_TOKEN="${HARDCODED_TOKEN}"
    export GH_PAT_TOKEN="${HARDCODED_TOKEN}"
    print_success "GitHub token configured"
    
    # Add token to current session
    if [ -f ~/.bashrc ]; then
        if ! grep -q "export GITHUB_TOKEN=" ~/.bashrc; then
            echo "export GITHUB_TOKEN=\"${HARDCODED_TOKEN}\"" >> ~/.bashrc
            echo "export GH_PAT_TOKEN=\"${HARDCODED_TOKEN}\"" >> ~/.bashrc
            print_success "Token added to ~/.bashrc for future sessions"
        fi
    fi
    
    echo ""
    
    # Re-enable exit on error
    set -e
}

# ============================================================================
# Deployment Functions
# ============================================================================

print_header() {
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}========================================${NC}"
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

# Check if environment is valid
validate_environment() {
    local env=$1
    for valid_env in "${VALID_ENVS[@]}"; do
        if [ "$env" == "$valid_env" ]; then
            return 0
        fi
    done
    return 1
}

# Get GitHub token
get_github_token() {
    # Token is already set from environment or hardcoded
    if [ -z "$GITHUB_TOKEN" ]; then
        print_error "GitHub token is required!"
        print_info "Please run ./setup-env.sh first to configure the token"
        exit 1
    fi
    print_success "GitHub token is configured"
}

# Check if GitHub CLI is available (optional, for better UX)
check_gh_cli() {
    if command -v gh &> /dev/null; then
        return 0
    else
        return 1
    fi
}

# Trigger workflow via GitHub API
trigger_workflow() {
    local repo=$1
    local env=$2
    
    local repo_url="https://api.github.com/repos/${GITHUB_USER}/${repo}"
    local workflow_url="${repo_url}/actions/workflows"
    
    # Try using workflow filename directly first (like manual commands)
    local workflow_file="deploy.yml"
    local dispatch_url="${repo_url}/actions/workflows/${workflow_file}/dispatches"
    
    print_info "Triggering workflow for ${repo} (env: ${env})..."
    
    # Verify token is set
    if [ -z "$GITHUB_TOKEN" ]; then
        print_error "GITHUB_TOKEN is empty for ${repo}"
        return 1
    fi
    
    # Try with filename first
    local response=$(curl -s -w "\n%{http_code}" -X POST \
        -H "Authorization: token ${GITHUB_TOKEN}" \
        -H "Accept: application/vnd.github.v3+json" \
        -H "Content-Type: application/json" \
        -d "{\"ref\":\"dev\",\"inputs\":{\"env\":\"${env}\"}}" \
        "${dispatch_url}")
    
    local http_code=$(echo "$response" | tail -n1)
    local body=$(echo "$response" | sed '$d')
    
    # If filename method works, return success
    if [ "$http_code" == "204" ]; then
        print_success "Workflow triggered successfully for ${repo}"
        return 0
    fi
    
    # If filename method fails, try to find workflow ID and try all workflows
    print_warning "Filename method failed (HTTP ${http_code}), trying all workflows..."
    
    local workflows_response=$(curl -s -H "Authorization: token ${GITHUB_TOKEN}" \
        -H "Accept: application/vnd.github.v3+json" \
        "${workflow_url}")
    
    # Check if we got a valid response
    if echo "$workflows_response" | grep -q '"message"'; then
        print_error "Failed to list workflows for ${repo}"
        echo "Response: ${workflows_response}"
        return 1
    fi
    
    # Try all workflows until one works
    local workflow_ids
    if command -v jq &> /dev/null; then
        # Get all workflow IDs, prioritize deploy.yml
        local deploy_workflow=$(echo "$workflows_response" | jq -r '.workflows[] | select(.path | contains("deploy.yml")) | .id' | head -1)
        if [ -n "$deploy_workflow" ] && [ "$deploy_workflow" != "null" ]; then
            workflow_ids="$deploy_workflow $(echo "$workflows_response" | jq -r '.workflows[].id' | grep -v "^${deploy_workflow}$" | tr '\n' ' ')"
        else
            workflow_ids=$(echo "$workflows_response" | jq -r '.workflows[].id' | tr '\n' ' ')
        fi
    else
        # Fallback: get all workflow IDs
        workflow_ids=$(echo "$workflows_response" | grep -oE '"id"\s*:\s*[0-9]+' | grep -oE '[0-9]+' | tr '\n' ' ')
    fi
    
    if [ -z "$workflow_ids" ]; then
        print_error "Could not find any workflows for ${repo}"
        return 1
    fi
    
    # Try each workflow ID
    for workflow_id in $workflow_ids; do
        dispatch_url="${repo_url}/actions/workflows/${workflow_id}/dispatches"
        
        response=$(curl -s -w "\n%{http_code}" -X POST \
            -H "Authorization: token ${GITHUB_TOKEN}" \
            -H "Accept: application/vnd.github.v3+json" \
            -H "Content-Type: application/json" \
            -d "{\"ref\":\"dev\",\"inputs\":{\"env\":\"${env}\"}}" \
            "${dispatch_url}")
        
        http_code=$(echo "$response" | tail -n1)
        body=$(echo "$response" | sed '$d')
        
        if [ "$http_code" == "204" ]; then
            print_success "Workflow triggered successfully for ${repo} (ID: ${workflow_id})"
            return 0
        fi
        
        # If it's not a "no workflow_dispatch" error, log it but continue trying
        if echo "$body" | grep -q "workflow_dispatch"; then
            continue  # Try next workflow
        fi
    done
    
    # If we get here, all workflows failed
    print_error "Failed to trigger any workflow for ${repo}"
    print_info "Tried workflow IDs: ${workflow_ids}"
    echo "Last response: ${body}"
    return 1
}

# Trigger workflow using GitHub CLI (if available)
trigger_workflow_gh_cli() {
    local repo=$1
    local env=$2
    
    print_info "Triggering workflow for ${repo} (env: ${env}) using GitHub CLI..."
    
    # Set token for GitHub CLI
    export GITHUB_TOKEN="${GITHUB_TOKEN}"
    
    if gh auth status &>/dev/null || echo "${GITHUB_TOKEN}" | gh auth login --with-token 2>/dev/null; then
        if gh workflow run deploy.yml \
            --repo "${GITHUB_USER}/${repo}" \
            --ref dev \
            --field env="${env}" 2>/dev/null; then
            print_success "Workflow triggered successfully for ${repo}"
            return 0
        fi
    fi
    
    # Fallback to API method
    print_warning "GitHub CLI method failed, trying API method..."
    trigger_workflow "$repo" "$env"
}

# Main deployment function
deploy_all() {
    local env=$1
    local success_count=0
    local fail_count=0
    local failed_repos=()
    
    # Disable exit on error for arithmetic operations
    set +e
    
    # Auto-setup environment first
    auto_setup
    
    print_header "Starting Deployment for Environment: ${env^^}"
    echo ""
    
    # Validate environment
    if ! validate_environment "$env"; then
        print_error "Invalid environment: ${env}"
        echo "Valid environments: ${VALID_ENVS[*]}"
        exit 1
    fi
    
    # Verify GitHub token is available and export it
    if [ -z "$GITHUB_TOKEN" ]; then
        print_error "GitHub token not found!"
        print_info "Please run ./setup-env.sh first"
        exit 1
    fi
    
    # Export token to ensure it's available
    export GITHUB_TOKEN="${GITHUB_TOKEN}"
    
    # Check if using GitHub CLI
    local use_gh_cli=false
    if check_gh_cli; then
        print_info "GitHub CLI detected. Using gh command for better performance."
        use_gh_cli=true
    else
        print_info "Using GitHub API directly."
    fi
    
    echo ""
    print_info "Deploying to ${#REPOS[@]} repositories..."
    echo ""
    
    # Deploy each repo
    for repo in "${REPOS[@]}"; do
        echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        print_info "Processing: ${repo}"
        
        if [ "$use_gh_cli" = true ]; then
            if trigger_workflow_gh_cli "$repo" "$env"; then
                success_count=$((success_count + 1))
            else
                fail_count=$((fail_count + 1))
                failed_repos+=("$repo")
            fi
        else
            if trigger_workflow "$repo" "$env"; then
                success_count=$((success_count + 1))
            else
                fail_count=$((fail_count + 1))
                failed_repos+=("$repo")
            fi
        fi
        
        echo ""
        sleep 1  # Small delay to avoid rate limiting
    done
    
    # Re-enable exit on error
    set -e
    
    # Summary
    echo ""
    print_header "Deployment Summary"
    print_success "Successful: ${success_count}/${#REPOS[@]}"
    
    if [ $fail_count -gt 0 ]; then
        print_error "Failed: ${fail_count}/${#REPOS[@]}"
        echo ""
        print_error "Failed repositories:"
        for repo in "${failed_repos[@]}"; do
            echo -e "${RED}  - ${repo}${NC}"
        done
        exit 1
    else
        print_success "All deployments triggered successfully! 🎉"
        echo ""
        print_info "Check GitHub Actions to monitor deployment progress:"
        echo "  https://github.com/${GITHUB_USER}/<repo>/actions"
    fi
}

# ============================================================================
# Main Script
# ============================================================================

# Check if environment argument is provided
if [ $# -eq 0 ]; then
    echo -e "${RED}Error: Environment argument is required${NC}"
    echo ""
    echo "Usage: $0 <environment>"
    echo ""
    echo "Valid environments:"
    for env in "${VALID_ENVS[@]}"; do
        echo "  - ${env}"
    done
    echo ""
    echo "Example: $0 smc"
    exit 1
fi

ENVIRONMENT=$(echo "$1" | tr '[:upper:]' '[:lower:]')

# Run deployment
deploy_all "$ENVIRONMENT"