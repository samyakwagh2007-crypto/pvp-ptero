
#!/usr/bin/env bash
# ==========================================
# PVP PTERO PANEL INSTALLER
# Neon Blue + Purple Terminal UI
# ==========================================

set -Eeuo pipefail

APP_NAME="PVP PTERO"
INSTALL_DIR="/opt/pvp-ptero"

# Colors
PURPLE='\033[38;5;135m'
BLUE='\033[38;5;45m'
CYAN='\033[38;5;51m'
GREEN='\033[38;5;82m'
RED='\033[38;5;196m'
WHITE='\033[1;37m'
RESET='\033[0m'

clear_screen() {
    clear 2>/dev/null || true
}

banner() {
    echo -e "${PURPLE}"
    echo " ____  __     __ ____   ____  _____ ____   ___ "
    echo "|  _ \ \ \   / /|  _ \ |  _ \| ____|  _ \ / _ \\"
    echo "| |_) | \ \ / / | |_) || |_) |  _| | |_) | | | |"
    echo "|  __/   \ V /  |  __/ |  __/| |___|  _ <| |_| |"
    echo "|_|       \_/   |_|    |_|   |_____|_| \_\\___/"
    echo -e "${RESET}"
    echo -e "${CYAN}       NEXT GENERATION GAME PANEL${RESET}"
    echo -e "${BLUE}       Installer v1.0${RESET}"
    echo
    echo -e "${PURPLE}============================================${RESET}"
}

success() {
    echo -e "${GREEN}[SUCCESS]${RESET} $1"
}

info() {
    echo -e "${CYAN}[INFO]${RESET} $1"
}

error() {
    echo -e "${RED}[ERROR]${RESET} $1" >&2
}

fail() {
    error "$1"
    exit 1
}

loading() {
    local message="$1"
    local i

    echo -ne "${BLUE}[${RESET}"
    for ((i=0; i<25; i++)); do
        echo -ne "${PURPLE}█${RESET}"
        sleep 0.025
    done
    echo -e "${BLUE}]${RESET} ${GREEN}DONE${RESET} - $message"
}

cleanup() {
    echo
    error "Installation failed. Check the error above."
}

trap cleanup ERR

clear_screen
banner

echo -e "${WHITE}Welcome to PVP Ptero Installer!${RESET}"
echo

# Root check
if [[ "$EUID" -ne 0 ]]; then
    fail "Please run this installer as root."
fi

# OS check
if [[ ! -f /etc/os-release ]]; then
    fail "Cannot identify operating system."
fi

. /etc/os-release

if [[ "${ID:-}" != "ubuntu" && "${ID:-}" != "debian" ]]; then
    fail "Currently supports Debian and Ubuntu only."
fi

success "Operating system: $PRETTY_NAME"
loading "System check"

# Package manager
command -v apt-get >/dev/null 2>&1 || fail "apt-get not found."

info "Updating package lists..."
apt-get update -y

loading "Updating package lists"

info "Installing basic dependencies..."
DEBIAN_FRONTEND=noninteractive apt-get install -y \
    curl \
    wget \
    git \
    ca-certificates \
    gnupg \
    lsb-release \
    nodejs \
    npm

loading "Installing dependencies"

# Create directories
info "Creating PVP Ptero directories..."

mkdir -p "$INSTALL_DIR"/{panel,node,logs,backups,config}

loading "Creating directories"

# Basic project information
cat > "$INSTALL_DIR/INSTALL_INFO.txt" <<EOF
PVP PTERO PANEL
===============

Installation directory: $INSTALL_DIR
Operating system: $PRETTY_NAME
Node.js: $(node --version 2>/dev/null || echo unavailable)
NPM: $(npm --version 2>/dev/null || echo unavailable)

This is the initial environment setup.
The actual panel application and node agent
must be added before server management works.
EOF

success "PVP Ptero base setup completed!"

echo
echo -e "${PURPLE}============================================${RESET}"
echo -e "${GREEN}       INSTALLATION BASE SETUP COMPLETE${RESET}"
echo -e "${PURPLE}============================================${RESET}"
echo
echo -e "${CYAN}Panel directory:${RESET} $INSTALL_DIR"
echo -e "${CYAN}Node.js:${RESET} $(node --version)"
echo -e "${CYAN}NPM:${RESET} $(npm --version)"
echo
echo -e "${YELLOW:-}${WHITE}Next: Add the panel backend and node agent.${RESET}"
echo
