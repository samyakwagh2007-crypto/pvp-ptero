
#!/usr/bin/env bash
# =========================================================
# PVP PTERO V3 - Panel + Wings + Cloudflare + Animation
# =========================================================

set -Eeuo pipefail

INSTALLER_URL="https://pterodactyl-installer.se"
TMP_INSTALLER="/tmp/pvp-ptero-upstream.sh"
CF_BIN="/usr/local/bin/cloudflared"
CF_DIR="/etc/cloudflared"

BLUE='\033[1;34m'
PURPLE='\033[1;35m'
CYAN='\033[1;36m'
GREEN='\033[1;32m'
RED='\033[1;31m'
YELLOW='\033[1;33m'
RESET='\033[0m'

trap 'rm -f "$TMP_INSTALLER"' EXIT

line() {
    echo -e "${PURPLE}====================================================${RESET}"
}

msg() {
    echo -e "${CYAN}[*]${RESET} $1"
}

success() {
    echo -e "${GREEN}[SUCCESS]${RESET} $1"
}

error() {
    echo -e "${RED}[ERROR]${RESET} $1"
}

pause() {
    echo
    read -rp "Press Enter to continue..."
}

logo() {
    clear
    echo -e "${BLUE}"
    cat <<'EOF'
 ____  __     __ ____    ____ _____ _____ ____   ___
|  _ \ \ \   / /|  _ \  |  _ \_   _| ____|  _ \ / _ \
| |_) | \ \ / / | |_) | | |_) || | |  _| | |_) | | | |
|  __/   \ V /  |  __/  |  __/ | | | |___|  _ <| |_| |
|_|       \_/   |_|     |_|    |_| |_____|_| \_\\___/
EOF
    echo -e "${RESET}"
    echo -e "${CYAN}             PVP PTERO V3 INSTALLER${RESET}"
    echo -e "${PURPLE}          NEON BLUE + PURPLE EDITION${RESET}"
    line
}

check_root() {
    if [[ "$EUID" -ne 0 ]]; then
        error "Run installer as root."
        echo "Command: sudo -i"
        exit 1
    fi
}

check_os() {
    if [[ ! -f /etc/os-release ]]; then
        error "Cannot identify OS."
        exit 1
    fi

    . /etc/os-release

    case "$ID:$VERSION_ID" in
        ubuntu:22.04|ubuntu:24.04|ubuntu:26.04|\
        debian:12|debian:13|\
        rocky:8*|rocky:9*|rocky:10*|\
        almalinux:8*|almalinux:9*|almalinux:10*)
            success "Detected: $PRETTY_NAME"
            ;;
        *)
            error "OS not listed as supported: $PRETTY_NAME"
            exit 1
            ;;
    esac
}

install_dependencies() {
    if command -v apt-get >/dev/null 2>&1; then
        apt-get update
        apt-get install -y curl ca-certificates
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y curl ca-certificates
    elif command -v yum >/dev/null 2>&1; then
        yum install -y curl ca-certificates
    else
        error "No supported package manager."
        return 1
    fi
}

run_upstream() {
    local mode="$1"

    install_dependencies

    msg "Downloading Pterodactyl community installer..."

    curl -fL --proto '=https' --tlsv1.2 \
        "$INSTALLER_URL" -o "$TMP_INSTALLER" || {
        error "Installer download failed."
        return 1
    }

    if [[ ! -s "$TMP_INSTALLER" ]]; then
        error "Downloaded installer is empty."
        return 1
    fi

    echo
    echo -e "${YELLOW}Unofficial community installer:${RESET}"
    echo "$INSTALLER_URL"
    echo "Source: https://github.com/pterodactyl-installer/pterodactyl-installer"
    echo
    read -rp "Run downloaded installer? (y/N): " confirm

    if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
        msg "Cancelled."
        return 0
    fi

    if [[ "$mode" == "panel" ]]; then
        msg "Select Panel installation in the upstream menu."
    else
        msg "Select Wings installation in the upstream menu."
    fi

    if bash "$TMP_INSTALLER"; then
        success "Upstream installer finished."
    else
        error "Upstream installer failed."
        return 1
    fi
}

install_cloudflared() {
    install_dependencies

    local arch
    arch="$(uname -m)"

    case "$arch" in
        x86_64|amd64) arch="amd64" ;;
        aarch64|arm64) arch="arm64" ;;
        armv7l) arch="arm" ;;
        *)
            error "Unsupported architecture: $arch"
            return 1
            ;;
    esac

    msg "Downloading Cloudflare Tunnel..."

    curl -fL --proto '=https' --tlsv1.2 \
        "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-${arch}" \
        -o "$CF_BIN" || {
        error "Cloudflared download failed."
        return 1
    }

    chmod 755 "$CF_BIN"
    "$CF_BIN" --version
    success "Cloudflared installed."
}

cloudflare_setup() {
    logo
    echo -e "${CYAN}CLOUDFLARE TUNNEL INSTALLATION${RESET}"
    line

    install_cloudflared || return 1

    mkdir -p "$CF_DIR"
    chmod 700 "$CF_DIR"

    echo
    msg "Starting Cloudflare login."
    echo "Open the authorization link and select your domain."
    echo

    "$CF_BIN" tunnel login || {
        error "Cloudflare login failed."
        return 1
    }

    local name domain port output uuid credentials

    echo
    read -rp "Tunnel name (example: pvp-panel): " name
    read -rp "Panel domain (example: panel.example.com): " domain
    read -rp "Panel local port [80]: " port
    port="${port:-80}"

    [[ "$name" =~ ^[a-zA-Z0-9_-]+$ ]] || {
        error "Invalid tunnel name."
        return 1
    }

    [[ "$domain" =~ ^[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$ ]] || {
        error "Invalid domain."
        return 1
    }

    [[ "$port" =~ ^[0-9]+$ ]] && ((port >= 1 && port <= 65535)) || {
        error "Invalid port."
        return 1
    }

    msg "Creating Cloudflare tunnel..."

    if ! output=$("$CF_BIN" tunnel create "$name" 2>&1); then
        echo "$output"
        error "Tunnel creation failed."
        return 1
    fi

    echo "$output"

    uuid="$(printf '%s\n' "$output" | grep -Eo \
        '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}' | head -n1 || true)"

    [[ -n "$uuid" ]] || {
        error "Could not identify tunnel ID."
        return 1
    }

    credentials="/root/.cloudflared/${uuid}.json"

    [[ -f "$credentials" ]] || {
        error "Tunnel credentials not found."
        return 1
    }

    cp "$credentials" "$CF_DIR/${uuid}.json"
    chmod 600 "$CF_DIR/${uuid}.json"

    msg "Creating DNS route..."

    "$CF_BIN" tunnel route dns "$name" "$domain" || {
        error "DNS route failed."
        return 1
    }

    msg "Writing tunnel configuration..."

    cat > "$CF_DIR/config.yml" <<EOF
tunnel: ${uuid}
credentials-file: ${CF_DIR}/${uuid}.json

ingress:
  - hostname: ${domain}
    service: http://127.0.0.1:${port}
  - service: http_status:404
EOF

    chmod 600 "$CF_DIR/config.yml"

    msg "Creating systemd service..."

    cat > /etc/systemd/system/cloudflared.service <<EOF
[Unit]
Description=Cloudflare Tunnel - PVP PTERO
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=${CF_BIN} --config ${CF_DIR}/config.yml tunnel run
Restart=on-failure
RestartSec=5s

[Install]
WantedBy=multi-user.target
EOF

    systemctl daemon-reload
    systemctl enable cloudflared
    systemctl restart cloudflared

    echo
    if systemctl is-active --quiet cloudflared; then
        success "Cloudflare Tunnel is running."
    else
        error "Tunnel service failed."
        echo "Logs: journalctl -u cloudflared -n 50 --no-pager"
        return 1
    fi

    echo
    echo "Tunnel: $name"
    echo "Domain: $domain"
    echo "Port: $port"
    echo
    pause
}

cloudflare_status() {
    logo
    systemctl status cloudflared --no-pager || true
    pause
}

cloudflare_menu() {
    while true; do
        logo
        echo -e "${GREEN}[1]${RESET} Install & Configure Cloudflare Tunnel"
        echo -e "${GREEN}[2]${RESET} Check Tunnel Status"
        echo -e "${GREEN}[3]${RESET} Restart Tunnel"
        echo -e "${RED}[4]${RESET} Back"
        line

        read -rp "Select option: " cfchoice

        case "$cfchoice" in
            1) cloudflare_setup || pause ;;
            2) cloudflare_status ;;
            3)
                systemctl restart cloudflared
                systemctl status cloudflared --no-pager || true
                pause
                ;;
            4) break ;;
            *)
                error "Invalid option."
                sleep 1
                ;;
        esac
    done
}

theme_info() {
    logo
    echo -e "${CYAN}THEMES & EXTENSIONS${RESET}"
    line
    echo "Install only themes compatible with your Panel version."
    echo "Backup your Panel before making changes."
    echo "Documentation: https://pterodactyl.io/"
    pause
}

goodbye_animation() {
    clear

    echo -e "${BLUE}"
    cat <<'EOF'
 ____  __     __ ____    ____ _____ _____ ____   ___
|  _ \ \ \   / /|  _ \  |  _ \_   _| ____|  _ \ / _ \
| |_) | \ \ / / | |_) | | |_) || | |  _| | |_) | | | |
|  __/   \ V /  |  __/  |  __/ | | | |___|  _ <| |_| |
|_|       \_/   |_|     |_|    |_| |_____|_| \_\\___/
EOF
    echo -e "${RESET}"

    echo
    for dots in "." ".." "..."; do
        clear
        echo
        echo -e "${CYAN}THANKS FOR USING PVP PTERO${dots}${RESET}"
        sleep 0.6
    done

    clear
    echo
    line
    echo -e "${GREEN}       THANKS FOR USING PVP PTERO!${RESET}"
    echo -e "${CYAN}                  GOODBYE!${RESET}"
    line
    echo
    sleep 2
    clear
    exit 0
}

menu() {
    while true; do
        logo
        echo -e "${GREEN}[1]${RESET} Install Pterodactyl Panel"
        echo -e "${GREEN}[2]${RESET} Install Wings"
        echo -e "${GREEN}[3]${RESET} Cloudflare Setup"
        echo -e "${GREEN}[4]${RESET} Themes & Extensions"
        echo -e "${RED}[5]${RESET} Exit"
        line

        read -rp "Select option [1-5]: " choice

        case "$choice" in
            1) run_upstream panel || true; pause ;;
            2) run_upstream wings || true; pause ;;
            3) cloudflare_menu ;;
            4) theme_info ;;
            5) goodbye_animation ;;
            *)
                error "Invalid option."
                sleep 1
                ;;
        esac
    done
}

main() {
    check_root
    check_os
    menu
}

main "$@"
