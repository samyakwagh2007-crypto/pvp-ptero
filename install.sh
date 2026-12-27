
#!/usr/bin/env bash
# ==================================================
# PVP PTERO - PANEL INSTALLER
# Menu Version 2.0
# ==================================================

set -Eeuo pipefail

APP="PVP PTERO"
INSTALL_DIR="/etc/pterodactyl"

PURPLE='\033[38;5;135m'
BLUE='\033[38;5;39m'
CYAN='\033[38;5;51m'
GREEN='\033[38;5;82m'
RED='\033[38;5;196m'
WHITE='\033[1;37m'
YELLOW='\033[38;5;220m'
RESET='\033[0m'

pause() {
    echo
    read -rp "Press Enter to continue..."
}

banner() {
    clear
    echo -e "${PURPLE}"
    cat <<'EOF'
 ____  __     __ ____    ____ _____ _____ ____   ___
|  _ \ \ \   / /|  _ \  |  _ \_   _| ____|  _ \ / _ \
| |_) | \ \ / / | |_) | | |_) || | |  _| | |_) | | | |
|  __/   \ V /  |  __/  |  __/ | | | |___|  _ <| |_| |
|_|       \_/   |_|     |_|    |_| |_____|_| \_\\___/
EOF
    echo -e "${RESET}"
    echo -e "${CYAN}       PTERODACTYL INSTALLATION MANAGER${RESET}"
    echo -e "${BLUE}       Version 2.0${RESET}"
    echo -e "${PURPLE}================================================${RESET}"
}

info() {
    echo -e "${CYAN}[INFO]${RESET} $1"
}

success() {
    echo -e "${GREEN}[SUCCESS]${RESET} $1"
}

warn() {
    echo -e "${YELLOW}[WARNING]${RESET} $1"
}

error() {
    echo -e "${RED}[ERROR]${RESET} $1"
}

check_root() {
    if [[ "$EUID" -ne 0 ]]; then
        error "Run this installer as root."
        return 1
    fi
}

check_os() {
    if [[ ! -f /etc/os-release ]]; then
        error "Cannot detect operating system."
        return 1
    fi

    source /etc/os-release

    case "${ID:-}" in
        ubuntu)
            case "${VERSION_ID:-}" in
                22.04|24.04|26.04) ;;
                *) error "Unsupported Ubuntu version."; return 1 ;;
            esac
            ;;
        debian)
            case "${VERSION_ID:-}" in
                12|13) ;;
                *) error "Unsupported Debian version."; return 1 ;;
            esac
            ;;
        *)
            error "Only supported Debian and Ubuntu versions are accepted."
            return 1
            ;;
    esac

    success "OS detected: $PRETTY_NAME"
}

# OPTION 1
panel_install() {
    banner
    echo -e "${CYAN}INSTALL PTERODACTYL PANEL${RESET}"
    echo

    warn "Fresh installation can change server configuration."
    read -rp "Continue to installation guide? (yes/no): " answer

    [[ "$answer" == "yes" ]] || return

    info "Pterodactyl Panel 2.0 requirements:"
    echo " - PHP 8.3 or 8.4"
    echo " - MariaDB / MySQL"
    echo " - Redis"
    echo " - NGINX or another supported web server"
    echo " - Composer 2"
    echo " - A domain name for production HTTPS"
    echo
    warn "Automated Panel installation is not configured in this version."
    info "Follow the official installation guide:"
    echo "https://docs.pterodactyl.io/v2/panel/getting-started"
    pause
}

# OPTION 2
wings_install() {
    banner
    echo -e "${CYAN}INSTALL WINGS${RESET}"
    echo

    check_root || return
    check_os || return

    if systemd-detect-virt 2>/dev/null | grep -Eqi 'openvz|lxc'; then
        warn "This virtualization may not support Docker."
        read -rp "Continue anyway? (yes/no): " answer
        [[ "$answer" == "yes" ]] || return
    fi

    if [[ -f "$INSTALL_DIR/config.yml" ]]; then
        warn "Existing Wings configuration found."
        warn "It will not be overwritten."
    fi

    read -rp "Install Docker and Wings binary? (yes/no): " answer
    [[ "$answer" == "yes" ]] || return

    info "Installing dependencies..."
    apt-get update
    apt-get install -y curl ca-certificates docker.io

    systemctl enable --now docker

    ARCH="$(uname -m)"
    case "$ARCH" in
        x86_64) WINGS_ARCH="amd64" ;;
        aarch64|arm64) WINGS_ARCH="arm64" ;;
        *) error "Unsupported architecture: $ARCH"; return 1 ;;
    esac

    mkdir -p "$INSTALL_DIR"

    info "Downloading Wings..."
    curl -fL \
      "https://github.com/pterodactyl/wings/releases/latest/download/wings_linux_${WINGS_ARCH}" \
      -o /usr/local/bin/wings

    chmod 755 /usr/local/bin/wings

    success "Docker and Wings binary installed."
    warn "Wings is NOT configured or started yet."
    echo
    info "Create a node in your Panel, then use its generated configuration command."
    echo "Official guide: https://docs.pterodactyl.io/v2/wings/installing"
    pause
}

# OPTION 3
cloudflare_setup() {
    banner
    echo -e "${CYAN}CLOUDFLARE SETUP${RESET}"
    echo
    info "Cloudflare setup requires your own domain."
    echo
    echo "1. Add your domain to Cloudflare."
    echo "2. Update your domain's nameservers."
    echo "3. Create DNS records for panel and node."
    echo "4. Configure SSL/TLS."
    echo
    warn "This option does not change DNS automatically."
    info "Cloudflare dashboard:"
    echo "https://dash.cloudflare.com/"
    pause
}

# OPTION 4
theme_extensions() {
    banner
    echo -e "${CYAN}THEME AND EXTENSIONS${RESET}"
    echo
    info "Pterodactyl 2.0 supports an extension system."
    echo "You need an installed Panel before adding extensions."
    echo
    info "Official extension documentation:"
    echo "https://docs.pterodactyl.io/v2/extensions"
    warn "No third-party theme or extension will be downloaded automatically."
    pause
}

# MAIN MENU
while true; do
    banner

    echo -e "${WHITE}Select an option:${RESET}"
    echo
    echo -e "${BLUE} [1]${RESET} Install Pterodactyl Panel (Fresh Installation)"
    echo -e "${BLUE} [2]${RESET} Install Wings (Fresh Installation)"
    echo -e "${BLUE} [3]${RESET} Cloudflare Setup"
    echo -e "${BLUE} [4]${RESET} Theme and Extensions"
    echo -e "${RED} [5]${RESET} Exit"
    echo
    echo -e "${PURPLE}================================================${RESET}"

    read -rp "Enter your choice [1-5]: " choice

    case "$choice" in
        1) panel_install ;;
        2) wings_install ;;
        3) cloudflare_setup ;;
        4) theme_extensions ;;
        5)
            echo -e "${GREEN}Thanks for using PVP PTERO!${RESET}"
            exit 0
            ;;
        *)
            error "Invalid choice. Select 1 to 5."
            sleep 1
            ;;
    esac
done
