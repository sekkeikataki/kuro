#!/bin/bash
# ==============================================================================
# Elite Black/Red Hyprland - Interactive Installer
# A checklist-style installer: pick exactly the components you want,
# and only those packages and services are set up.
# Usage: ./setup.sh
# ==============================================================================

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
PKG_FILE="$REPO_DIR/packages.txt"

# --- Colors for Terminal Output ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color (Reset)

# --- Visual Banner ---
show_banner() {
    clear
    echo -e "${RED}"
    echo "  ███████╗██╗     ██╗████████╗███████╗"
    echo "  ██╔════╝██║     ██║╚══██╔══╝██╔════╝"
    echo "  █████╗  ██║     ██║   ██║   █████╗  "
    echo "  ██╔══╝  ██║     ██║   ██║   ██╔══╝  "
    echo "  ███████╗███████╗██║   ██║   ███████╗"
    echo "  ╚══════╝╚══════╝╚═╝   ╚═╝   ╚══════╝"
    echo -e "  ${NC}${RED}Elite Black/Red Hyprland Config${NC}"
    echo -e "  ${CYAN}Interactive Installer - pick your components${NC}"
    echo ""
}

# --- Helper Functions ---
print_success() { echo -e "${GREEN}SUCCESS: $1${NC}"; }
print_error() { echo -e "${RED}ERROR: $1${NC}"; }
print_warning() { echo -e "${YELLOW}WARNING: $1${NC}"; }
print_info() { echo -e "${BLUE}INFO: $1${NC}"; }

# ==============================================================================
# Phase 1: AUR helper (installs yay automatically if none is present)
# ==============================================================================
check_aur_helper() {
    if command -v yay >/dev/null 2>&1; then
        AUR_HELPER="yay"
    elif command -v paru >/dev/null 2>&1; then
        AUR_HELPER="paru"
    else
        print_warning "No AUR helper (yay or paru) found. Some components come from the AUR."
        read -rp "Install 'yay' now? (y/n): " confirm
        if [[ $confirm == [yY]* ]]; then
            print_info "Installing build tools and yay..."
            sudo pacman -S --needed --noconfirm git base-devel || { print_error "Could not install build tools."; exit 1; }
            tmpdir=$(mktemp -d)
            git clone https://aur.archlinux.org/yay.git "$tmpdir/yay" && \
                (cd "$tmpdir/yay" && makepkg -si --noconfirm)
            rm -rf "$tmpdir"
            command -v yay >/dev/null 2>&1 || { print_error "yay installation failed."; exit 1; }
            AUR_HELPER="yay"
            print_success "yay installed."
        else
            print_error "An AUR helper is required. Aborting."
            exit 1
        fi
    fi
    print_info "Using $AUR_HELPER as your package manager."
}

# ==============================================================================
# Phase 2: Component selection (whiptail checklist, plain prompts as fallback)
# Groups are defined in packages.txt as '## <id> - <Description>'.
# ==============================================================================
get_group_ids()      { awk '/^## / {print $2}' "$PKG_FILE"; }
get_group_desc()     { awk -v id="$1" 'BEGIN{FS=" - "} /^## /{split($1,a," "); if (a[2]==id) print $2}' "$PKG_FILE"; }
get_group_packages() { awk -v id="$1" '/^## /{f=($2==id); next} f && /^[a-zA-Z0-9]/ {print $1}' "$PKG_FILE"; }

select_components() {
    local items=() id
    for id in $(get_group_ids); do
        [[ "$id" == "core" ]] && continue
        items+=("$id" "$(get_group_desc "$id")" ON)
    done
    # Extra, non-package steps:
    items+=("grubtheme" "Elite GRUB boot theme (needs sudo)" OFF)

    if command -v whiptail >/dev/null 2>&1; then
        SELECTED=$(whiptail --title "Elite Hyprland Installer" \
            --checklist "\nThe core desktop is always installed.\nSPACE = toggle a component, ENTER = confirm, ESC = cancel:" \
            22 76 12 "${items[@]}" 3>&1 1>&2 2>&3) || { print_warning "Installation cancelled."; exit 0; }
        SELECTED=${SELECTED//\"/}
    else
        print_warning "whiptail not found - using simple prompts instead."
        SELECTED=""
        local i=0 ans
        while [[ $i -lt ${#items[@]} ]]; do
            read -rp "Include '${items[$i]}' - ${items[$((i+1))]}? (y/n): " ans
            [[ $ans == [yY]* ]] && SELECTED="$SELECTED ${items[$i]}"
            i=$((i+3))
        done
    fi
    read -ra SELECTED_ARR <<< "$SELECTED"
}

selected() {
    local id
    for id in "${SELECTED_ARR[@]}"; do
        [[ "$id" == "$1" ]] && return 0
    done
    return 1
}

# ==============================================================================
# Phase 3: Install the packages for the chosen components
# ==============================================================================
install_packages() {
    echo -e "${MAGENTA}--- Installing Packages ---${NC}"
    local pkgs=() id
    mapfile -t pkgs < <(get_group_packages core)
    for id in "${SELECTED_ARR[@]}"; do
        [[ "$id" == "grubtheme" ]] && continue
        local grp=()
        mapfile -t grp < <(get_group_packages "$id")
        pkgs+=("${grp[@]}")
    done
    echo -e "${CYAN}Installing: ${pkgs[*]}${NC}"
    $AUR_HELPER -S --needed "${pkgs[@]}" || print_warning "Some packages failed to install - check the output above."
    echo ""
}

# ==============================================================================
# Phase 4: Deploy the dotfiles (with backups; unpicked features stay dormant
# because every optional script checks for its tools at runtime)
# ==============================================================================
deploy_dotfiles() {
    echo -e "${MAGENTA}--- Deploying Configuration ---${NC}"
    CONFIG_DIR="$HOME/.config"
    DOTFILES_DIR="$REPO_DIR/dotfiles/.config"

    COMPONENTS=("hypr" "rofi" "waybar" "swaync" "wlogout" "alacritty" "wallust")

    for COMP in "${COMPONENTS[@]}"; do
        TARGET="$CONFIG_DIR/$COMP"
        BACKUP=""
        # If the folder already exists, we back it up instead of deleting it.
        if [ -d "$TARGET" ]; then
            BACKUP="${TARGET}_backup_$(date +%Y%m%d_%H%M%S)"
            print_warning "$TARGET already exists. Creating a backup at $BACKUP"
            mv "$TARGET" "$BACKUP"
        fi
        print_info "Copying $COMP configuration..."
        cp -r "$DOTFILES_DIR/$COMP" "$CONFIG_DIR/"

        # Machine-specific settings (monitors etc.) live in hypr/local.conf.
        # Restore the previous one so redeploys never wipe your layout.
        if [ "$COMP" = "hypr" ] && [ -n "$BACKUP" ] && [ -f "$BACKUP/local.conf" ]; then
            print_info "Preserving your existing machine-specific local.conf..."
            cp "$BACKUP/local.conf" "$TARGET/local.conf"
        fi
    done

    # Make sure all scripts can actually run
    print_info "Setting executable permissions for custom scripts..."
    chmod +x "$CONFIG_DIR/hypr/scripts/"*.sh 2>/dev/null
    chmod +x "$CONFIG_DIR/rofi/scripts/"*.sh 2>/dev/null

    # Seed the wallpaper library so hyprlock and the wallpaper selector
    # work out of the box (both read ~/Pictures/Wallpapers).
    WALLPAPER_DIR="$HOME/Pictures/Wallpapers"
    mkdir -p "$WALLPAPER_DIR"
    if [ ! -f "$WALLPAPER_DIR/elite_v2.png" ]; then
        print_info "Adding the default Elite wallpaper to $WALLPAPER_DIR..."
        cp "$REPO_DIR/system/sddm/elite_v2.png" "$WALLPAPER_DIR/elite_v2.png"
    fi

    print_success "Configurations have been successfully deployed."
    echo ""
}

# ==============================================================================
# Phase 5: Per-component service setup
# ==============================================================================
setup_interconnect() {
    echo -e "${MAGENTA}--- Multi-PC Interconnect (needs sudo) ---${NC}"
    print_info "Enabling the SSH and mDNS discovery services..."
    sudo systemctl enable --now sshd avahi-daemon

    # Let this machine resolve <hostname>.local names (nss-mdns)
    if ! grep -q 'mdns' /etc/nsswitch.conf; then
        print_info "Enabling .local hostname resolution in /etc/nsswitch.conf..."
        sudo sed -i 's/^hosts: */&mdns_minimal [NOTFOUND=return] /' /etc/nsswitch.conf
    fi

    # SSH key for passwordless access between your machines
    if [ ! -f "$HOME/.ssh/id_ed25519" ]; then
        print_info "Generating an SSH key for this machine..."
        ssh-keygen -t ed25519 -N "" -f "$HOME/.ssh/id_ed25519" -q
    fi
    print_success "Interconnect enabled."
    echo ""
}

setup_streaming() {
    echo -e "${MAGENTA}--- Desktop Streaming Host (Sunshine) ---${NC}"
    read -rp "Enable the Sunshine streaming host permanently on this machine? (y/n): " confirm
    if [[ $confirm == [yY]* ]]; then
        systemctl --user enable --now sunshine
        print_success "Sunshine enabled. Pair once from Moonlight on your other PC"
        print_info "(the PIN prompt lives at https://localhost:47990 on this machine)."
    else
        print_info "You can toggle it anytime with SUPER+SHIFT+M."
    fi
    echo ""
}

setup_grub_theme() {
    echo -e "${MAGENTA}--- Elite GRUB Theme (needs sudo) ---${NC}"
    # We ONLY install the theme and point GRUB_THEME at it. We deliberately
    # do NOT copy system/grub/config - it contains machine-specific kernel
    # parameters (see the note in that file).
    if [ -f /etc/default/grub ] && command -v grub-mkconfig >/dev/null 2>&1; then
        print_info "Installing GRUB theme to /boot/grub/themes/elite..."
        sudo mkdir -p /boot/grub/themes/elite
        sudo cp -r "$REPO_DIR/system/grub/theme/." /boot/grub/themes/elite/
        if grep -q '^GRUB_THEME=' /etc/default/grub; then
            sudo sed -i 's|^GRUB_THEME=.*|GRUB_THEME="/boot/grub/themes/elite/theme.txt"|' /etc/default/grub
        else
            echo 'GRUB_THEME="/boot/grub/themes/elite/theme.txt"' | sudo tee -a /etc/default/grub >/dev/null
        fi
        print_info "Regenerating the GRUB config..."
        sudo grub-mkconfig -o /boot/grub/grub.cfg
        print_success "GRUB theme installed."
    else
        print_warning "GRUB not detected on this system. Skipping."
    fi
    echo ""
}

# ==============================================================================
# Phase 6: Final summary
# ==============================================================================
show_summary() {
    echo -e "${GREEN}=========================================${NC}"
    echo -e "${GREEN}   Setup complete! Welcome to Hyprland   ${NC}"
    echo -e "${GREEN}=========================================${NC}"
    echo -e "${CYAN}Installed components: core ${SELECTED_ARR[*]}${NC}"
    echo ""
    if selected network; then
        echo -e "${YELLOW}Interconnect: run 'ssh-copy-id $USER@<other-pc>.local' once per"
        echo -e "direction so remote screen viewing and passwordless SSH work.${NC}"
    fi
    echo -e "${YELLOW}SDDM login theme (optional): copy system/sddm/theme.conf into your SDDM"
    echo -e "theme's folder and system/sddm/elite_v2.png into its backgrounds/ dir.${NC}"
    echo -e "${YELLOW}Log out and back into Hyprland to apply everything.${NC}"
    echo -e "${YELLOW}Press SUPER+H after logging in for the keybind cheat sheet.${NC}"
}

# --- Execution Flow ---
show_banner
check_aur_helper
select_components
install_packages
deploy_dotfiles
selected network && setup_interconnect
selected streaming && setup_streaming
selected grubtheme && setup_grub_theme
show_summary
