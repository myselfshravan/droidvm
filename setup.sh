#!/data/data/com.termux/files/usr/bin/bash
#
# DroidVM Setup Script
# Turn your old Android phone into a cloud server
#
# Usage: curl -fsSL https://raw.githubusercontent.com/myselfshravan/droidvm/main/setup.sh | bash
#        or: ./setup.sh [--level basic|private|public|full]
#
# https://github.com/myselfshravan/droidvm

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m' # No Color

# Symbols
CHECK="✓"
CROSS="✗"
ARROW="→"
STAR="★"

# Version
VERSION="1.0.0"

# Globals
# State (logs) lives apart from the repo checkout so the final step can clone
# into ~/droidvm without colliding with the log directory.
STATE_DIR="${DROIDVM_STATE_DIR:-$HOME/.droidvm}"
LOG_FILE="$STATE_DIR/setup.log"
REPO_DIR="${DROIDVM_REPO_DIR:-$HOME/droidvm}"
LEVEL="full"

# Interactive input must come from the terminal, not stdin: under
# `curl ... | bash` stdin IS the script, and `read` would swallow it.
TTY="${DROIDVM_TTY:-/dev/tty}"

# ==============================================================================
# Helper Functions
# ==============================================================================

print_banner() {
    echo -e "${CYAN}"
    echo "╔═══════════════════════════════════════════════════╗"
    echo "║                                                   ║"
    echo "║              ${WHITE}DroidVM Setup v${VERSION}${CYAN}               ║"
    echo "║     Turn your phone into a cloud server          ║"
    echo "║                                                   ║"
    echo "╚═══════════════════════════════════════════════════╝"
    echo -e "${NC}"
}

# Step numbers are tracked globally so they stay correct for every --level.
STEP_INDEX=0
STEP_TOTAL=0

print_step() {
    local message=$3
    STEP_INDEX=$((STEP_INDEX + 1))
    echo -e "\n${BLUE}[${STEP_INDEX}/${STEP_TOTAL}]${NC} ${WHITE}${message}${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

print_success() {
    echo -e "${GREEN}${CHECK}${NC} $1"
}

print_error() {
    echo -e "${RED}${CROSS}${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC}  $1"
}

print_info() {
    echo -e "${CYAN}ℹ${NC}  $1"
}

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG_FILE"
}

# ask VAR "prompt" -- read one line from the terminal into VAR
ask() {
    local __var=$1 __prompt=$2 __reply=""
    printf '%s' "$__prompt" >&2
    IFS= read -r __reply < "$TTY" || true
    printf -v "$__var" '%s' "$__reply"
}

pause() {
    local _ignored
    ask _ignored "$1"
}

usage() {
    cat << USAGE
DroidVM Setup v${VERSION}

Usage: ./setup.sh [--level basic|private|public|full] [--help]

Levels:
  basic    base packages, SSH, tmux, Python + uv
  private  basic + Tailscale walkthrough (reach the phone from anywhere)
  public   basic + Ubuntu (proot) + Cloudflare Tunnel (public HTTPS)
  full     everything (default)
USAGE
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --level)
                [[ $# -ge 2 ]] || { print_error "--level needs a value"; usage; exit 2; }
                LEVEL="$2"; shift 2 ;;
            --level=*)
                LEVEL="${1#*=}"; shift ;;
            -h|--help)
                usage; exit 0 ;;
            *)
                print_error "Unknown argument: $1"; usage; exit 2 ;;
        esac
    done
    case "$LEVEL" in
        basic|private|public|full) ;;
        *) print_error "Invalid level: $LEVEL"; usage; exit 2 ;;
    esac
}

# Prints the ordered list of setup steps for a level.
steps_for_level() {
    local base="setup_base_packages setup_ssh setup_tmux setup_python"
    case "$1" in
        basic)   echo "$base setup_droidvm_tools" ;;
        private) echo "$base setup_tailscale_guide setup_droidvm_tools" ;;
        public)  echo "$base setup_proot_ubuntu setup_cloudflared setup_droidvm_tools" ;;
        full)    echo "$base setup_tailscale_guide setup_proot_ubuntu setup_cloudflared setup_droidvm_tools" ;;
    esac
}

check_network() {
    curl -fsS --max-time 10 -o /dev/null https://github.com 2>/dev/null
}

# Prints free space in $HOME as whole GB (integer). No bc dependency.
free_gb() {
    local kb
    kb=$(df -Pk "$HOME" 2>/dev/null | awk 'NR==2 {print $4}')
    echo $(( ${kb:-0} / 1024 / 1024 ))
}

# ==============================================================================
# Setup Functions
# ==============================================================================

preflight_checks() {
    echo -e "\n${WHITE}Running pre-flight checks...${NC}\n"

    # Check Termux
    if [[ -d "/data/data/com.termux" ]]; then
        print_success "Running in Termux"
    else
        print_error "Not running in Termux"
        exit 1
    fi

    # Check network (ping is often unavailable/blocked on Android)
    if check_network; then
        print_success "Network connectivity"
    else
        print_error "No network connection"
        exit 1
    fi

    # Check storage
    local storage
    storage=$(free_gb)
    if (( storage < 1 )); then
        print_warning "Low storage space: under 1GB free (Ubuntu needs ~1GB)"
    else
        print_success "Storage available: ${storage}GB"
    fi

    # Check Android version
    local android_version
    android_version=$(getprop ro.build.version.release 2>/dev/null || echo "Unknown")
    print_info "Android version: $android_version"

    echo ""
    print_warning "Important: Disable battery optimization for Termux!"
    print_info "Go to: Settings → Apps → Termux → Battery → Unrestricted"
    echo ""
    print_info "Setup level: $LEVEL"
    pause "Press ENTER to continue (or Ctrl+C to exit)..."
}

setup_base_packages() {
    print_step 1 8 "Installing base packages"

    log "Starting base package installation"

    echo -e "${CYAN}Updating package lists...${NC}"
    pkg update -y >> "$LOG_FILE" 2>&1
    print_success "Package lists updated"

    echo -e "${CYAN}Upgrading existing packages...${NC}"
    pkg upgrade -y >> "$LOG_FILE" 2>&1
    print_success "Packages upgraded"

    echo -e "${CYAN}Installing core packages...${NC}"
    pkg install -y \
        openssh \
        tmux \
        git \
        wget \
        curl \
        python \
        python-pip \
        proot-distro \
        >> "$LOG_FILE" 2>&1

    print_success "Core packages installed"
    log "Base packages installed successfully"
}

setup_ssh() {
    print_step 2 8 "Configuring SSH server"

    log "Setting up SSH"

    # Set password
    echo -e "\n${YELLOW}Set a password for SSH access:${NC}"
    passwd < "$TTY"

    # Start SSH (no-op if already running)
    pgrep -x sshd > /dev/null || sshd

    # Get IP
    local ip
    ip=$(ip addr show wlan0 2>/dev/null | grep 'inet ' | awk '{print $2}' | cut -d/ -f1)

    print_success "SSH server started on port 8022"
    print_info "Connect with: ssh -p 8022 $(whoami)@${ip:-YOUR_IP}"

    # Add to bashrc for auto-start
    if ! grep -q "sshd" ~/.bashrc 2>/dev/null; then
        echo "# Auto-start SSH server" >> ~/.bashrc
        echo "sshd 2>/dev/null" >> ~/.bashrc
        print_success "SSH auto-start configured"
    fi

    log "SSH setup completed"
}

setup_tmux() {
    print_step 3 8 "Setting up tmux"

    log "Configuring tmux"

    # Create tmux config
    cat > ~/.tmux.conf << 'EOF'
# DroidVM tmux configuration

# Better prefix
set -g prefix C-a
unbind C-b
bind C-a send-prefix

# Start windows at 1
set -g base-index 1
setw -g pane-base-index 1

# Easy reload
bind r source-file ~/.tmux.conf \; display "Config reloaded!"

# Split panes
bind | split-window -h
bind - split-window -v

# Status bar
set -g status-style bg=black,fg=white
set -g status-left "#[fg=green]#S "
set -g status-right "#[fg=cyan]%H:%M"

# Activity
setw -g monitor-activity on
set -g visual-activity on

# History
set -g history-limit 10000
EOF

    print_success "tmux configuration installed"

    # Add helpful aliases (once)
    if ! grep -q "# DroidVM aliases" ~/.bashrc 2>/dev/null; then
    cat >> ~/.bashrc << 'EOF'

# DroidVM aliases
alias ta='tmux attach -t'
alias tl='tmux ls'
alias tn='tmux new -s'
EOF
    fi

    print_success "tmux aliases added"
    log "tmux setup completed"
}

setup_python() {
    print_step 4 8 "Configuring Python environment"

    log "Setting up Python"

    # Termux forbids `pip install --upgrade pip` (it breaks the python-pip
    # package), so pip is managed by pkg. uv ships as a native Termux package.
    if pkg install -y uv >> "$LOG_FILE" 2>&1 || pip install uv >> "$LOG_FILE" 2>&1; then
        print_success "uv package manager installed"
    else
        print_warning "Could not install uv (see $LOG_FILE); pip still works"
    fi

    print_info "Python $(python --version | cut -d' ' -f2) ready"
    log "Python setup completed"
}

setup_tailscale_guide() {
    print_step 5 8 "Tailscale setup guide"

    echo -e "\n${WHITE}Tailscale gives you private VPN access from anywhere.${NC}\n"

    echo "Steps:"
    echo "  1. Install Tailscale app from Play Store"
    echo "  2. Open the app and sign in"
    echo "  3. Tap Connect"
    echo "  4. Note your Tailscale IP (100.x.x.x)"
    echo ""
    echo "Once connected, you can SSH from anywhere:"
    echo "  ssh -p 8022 $(whoami)@YOUR_TAILSCALE_IP"
    echo ""

    local choice
    ask choice "Press ENTER when done, or 's' to skip: "
    if [[ "$choice" == "s" ]]; then
        print_warning "Skipped Tailscale setup"
    else
        print_success "Tailscale guide completed"
    fi
}

setup_proot_ubuntu() {
    print_step 6 8 "Setting up Ubuntu environment"

    log "Installing proot Ubuntu"

    echo -e "${CYAN}Installing Ubuntu via proot-distro...${NC}"
    echo "This may take several minutes..."

    if proot-distro login ubuntu -- true > /dev/null 2>&1; then
        print_success "Ubuntu already installed"
    else
        proot-distro install ubuntu >> "$LOG_FILE" 2>&1
        print_success "Ubuntu rootfs installed"
    fi

    # Pre-configure Ubuntu
    echo -e "${CYAN}Pre-configuring Ubuntu...${NC}"

    proot-distro login ubuntu -- bash -c "
        apt update
        apt install -y curl wget
    " >> "$LOG_FILE" 2>&1

    print_success "Ubuntu pre-configured with curl and wget"
    log "proot Ubuntu setup completed"
}

setup_cloudflared() {
    print_step 7 8 "Cloudflare Tunnel setup"

    echo -e "\n${WHITE}Cloudflare Tunnel gives you public HTTPS URLs.${NC}\n"

    local has_domain tunnel_name subdomain domain
    ask has_domain "Do you have a domain on Cloudflare? [y/n]: "

    if [[ "$has_domain" != "y" ]]; then
        print_warning "Skipping Cloudflare Tunnel setup"
        print_info "You can set this up later manually"
        return
    fi

    log "Starting Cloudflare Tunnel setup"

    # Install cloudflared in Ubuntu
    echo -e "${CYAN}Installing cloudflared in Ubuntu...${NC}"

    proot-distro login ubuntu -- bash -c "
        cd /root
        wget -q https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-arm64 -O cloudflared
        chmod +x cloudflared
        mv cloudflared /usr/local/bin/
        cloudflared --version
    " 2>&1 | tee -a "$LOG_FILE"

    print_success "cloudflared installed"

    # Authenticate
    echo -e "\n${YELLOW}Authentication required:${NC}"
    echo "A URL will be printed. Open it in your browser and authorize."
    echo ""

    proot-distro login ubuntu -- cloudflared tunnel login < "$TTY"

    print_success "Authenticated with Cloudflare"

    # Create tunnel
    ask tunnel_name "Enter a name for your tunnel (e.g., droidvm-tunnel): "

    proot-distro login ubuntu -- cloudflared tunnel create "$tunnel_name" 2>&1 | tee -a "$LOG_FILE"

    print_success "Tunnel '$tunnel_name' created"

    # Get tunnel ID
    local tunnel_id
    tunnel_id=$(proot-distro login ubuntu -- cloudflared tunnel list | awk -v n="$tunnel_name" '$2 == n {print $1}')

    # Configure ingress
    ask subdomain "Enter subdomain for API (e.g., api): "
    ask domain "Enter your domain (e.g., example.com): "

    proot-distro login ubuntu -- bash -c "
        cat > /root/.cloudflared/config.yml << EOFCFG
tunnel: $tunnel_id
credentials-file: /root/.cloudflared/${tunnel_id}.json

ingress:
  - hostname: ${subdomain}.${domain}
    service: http://localhost:8000
  - service: http_status:404
EOFCFG
    "

    print_success "Tunnel configuration created"

    # Create DNS route
    proot-distro login ubuntu -- cloudflared tunnel route dns "$tunnel_name" "${subdomain}.${domain}" 2>&1 | tee -a "$LOG_FILE"

    print_success "DNS route created for ${subdomain}.${domain}"

    # Start tunnel in tmux
    echo -e "${CYAN}Starting tunnel in background...${NC}"

    tmux new-session -d -s cloudflared "proot-distro login ubuntu -- cloudflared tunnel run $tunnel_name"

    print_success "Tunnel running in tmux session 'cloudflared'"
    print_info "Your API will be at: https://${subdomain}.${domain}"

    log "Cloudflare Tunnel setup completed"
}

setup_droidvm_tools() {
    print_step 8 8 "Fetching DroidVM guides"

    log "Installing DroidVM Tools"

    if [[ -d "$REPO_DIR/.git" ]]; then
        git -C "$REPO_DIR" pull --ff-only >> "$LOG_FILE" 2>&1 || true
        print_success "Repository already present at $REPO_DIR"
    else
        echo -e "${CYAN}Cloning droidvm...${NC}"
        git clone https://github.com/myselfshravan/droidvm.git "$REPO_DIR" >> "$LOG_FILE" 2>&1
        print_success "Repository cloned"
    fi

    print_info "DroidVM repository at $REPO_DIR"
    print_info "You can now build your own API using the setup as reference"
    print_info "See docs/ folder for guides and examples"

    log "DroidVM Tools setup completed"
}

finalize() {
    echo -e "\n${GREEN}"
    echo "╔═══════════════════════════════════════════════════╗"
    echo "║                                                   ║"
    echo "║          🎉 DroidVM Setup Complete! 🎉           ║"
    echo "║                                                   ║"
    echo "╚═══════════════════════════════════════════════════╝"
    echo -e "${NC}"

    local ip
    ip=$(ip addr show wlan0 2>/dev/null | grep 'inet ' | awk '{print $2}' | cut -d/ -f1)

    echo -e "${WHITE}Your phone is now a cloud server!${NC}\n"

    echo "SSH Access:"
    echo "  ${ARROW} Local:     ssh -p 8022 $(whoami)@${ip:-YOUR_IP}"
    echo "  ${ARROW} Tailscale: ssh -p 8022 $(whoami)@YOUR_TAILSCALE_IP"
    echo ""

    echo "API Access:"
    echo "  ${ARROW} Local:  http://localhost:8000"
    echo "  ${ARROW} Public: https://YOUR_DOMAIN (if configured)"
    echo ""

    echo "tmux sessions:"
    tmux ls 2>/dev/null || echo "  (none running)"
    echo ""

    echo "Next steps:"
    echo "  1. Build your API following the guides in $REPO_DIR/docs/"
    echo "  2. Test with: curl http://localhost:8000/status"
    echo "  3. Read docs: less $REPO_DIR/README.md"
    echo ""

    echo -e "${CYAN}Need help? https://github.com/myselfshravan/droidvm/issues${NC}"
    echo ""
    echo -e "${GREEN}Happy hacking! ${STAR}${NC}"

    log "Setup completed successfully"
}

# ==============================================================================
# Main
# ==============================================================================

main() {
    parse_args "$@"
    print_banner

    mkdir -p "$STATE_DIR"
    touch "$LOG_FILE"

    log "DroidVM Setup started - Version $VERSION - level $LEVEL"

    preflight_checks
    local step steps
    steps=$(steps_for_level "$LEVEL")
    STEP_TOTAL=$(wc -w <<< "$steps" | tr -d ' ')
    for step in $steps; do
        "$step"
    done
    finalize
}

# Run main unless sourced (tests source this file to exercise the helpers).
# Under `curl | bash`, BASH_SOURCE is empty, so main still runs.
if [[ "${BASH_SOURCE[0]:-$0}" == "$0" ]]; then
    main "$@"
fi
