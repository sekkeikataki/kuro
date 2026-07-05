#!/bin/bash
# ==============================================================================
# Installer Script for Elite Black/Red Hyprland Config
# This script installs all necessary packages and deploys the dotfiles.
# ==============================================================================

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
    echo -e "  ${CYAN}Premium System Configuration${NC}"
    echo ""
}

# --- Helper Functions ---
print_success() { echo -e "${GREEN}SUCCESS: $1${NC}"; }
print_error() { echo -e "${RED}ERROR: $1${NC}"; }
print_warning() { echo -e "${YELLOW}WARNING: $1${NC}"; }
print_info() { echo -e "${BLUE}INFO: $1${NC}"; }

# --- Phase 1: Check for Package Manager ---
# We need an AUR helper like 'yay' or 'paru' because many tools are in the AUR.
check_aur_helper() {
    if command -v yay >/dev/null 2>&1; then
        AUR_HELPER="yay"
    elif command -v paru >/dev/null 2>&1; then
        AUR_HELPER="paru"
    else
        print_error "No AUR helper (yay or paru) found. Please install one first!"
        exit 1
    fi
    print_info "Using $AUR_HELPER as your package manager."
}

# --- Phase 2: Install System Dependencies ---
install_packages() {
    echo -e "${MAGENTA}--- Step 1: Package Installation ---${NC}"
    read -p "Would you like to install the required system packages? (y/n): " confirm
    if [[ $confirm == [yY] || $confirm == [yY][eE][sS] ]]; then
        print_info "Reading the list of packages from packages.txt..."
        PACKAGES=$(grep -v '^#' packages.txt | xargs)
        echo -e "${CYAN}Installing the following tools: $PACKAGES${NC}"
        $AUR_HELPER -S --needed $PACKAGES
        print_success "All packages have been installed."
    else
        print_warning "Skipping package installation. Make sure you have the tools manually!"
    fi
    echo ""
}

# --- Phase 3: Deploy Configuration Files ---
deploy_dotfiles() {
    echo -e "${MAGENTA}--- Step 2: Config Deployment ---${NC}"
    read -p "Would you like to copy the dotfiles to your ~/.config folder? (y/n): " confirm
    if [[ $confirm == [yY] || $confirm == [yY][eE][sS] ]]; then
        CONFIG_DIR="$HOME/.config"
        DOTFILES_DIR="$(pwd)/dotfiles/.config"

        # List of folders to copy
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
            cp "$(pwd)/system/sddm/elite_v2.png" "$WALLPAPER_DIR/elite_v2.png"
        fi

        print_success "Configurations have been successfully deployed."
    else
        print_warning "Skipping configuration deployment."
    fi
    echo ""
}

# --- Phase 4: System Themes (GRUB + SDDM) - Optional ---
deploy_system_themes() {
    echo -e "${MAGENTA}--- Step 3: System Themes (Optional, requires sudo) ---${NC}"

    # GRUB theme: we ONLY install the theme and point GRUB_THEME at it.
    # We deliberately do NOT copy system/grub/config - it contains
    # machine-specific kernel parameters (see the note in that file).
    read -p "Install the Elite GRUB boot theme? (y/n): " confirm
    if [[ $confirm == [yY] || $confirm == [yY][eE][sS] ]]; then
        if [ -f /etc/default/grub ] && command -v grub-mkconfig >/dev/null 2>&1; then
            print_info "Installing GRUB theme to /boot/grub/themes/elite..."
            sudo mkdir -p /boot/grub/themes/elite
            sudo cp -r "$(pwd)/system/grub/theme/." /boot/grub/themes/elite/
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
    else
        print_warning "Skipping GRUB theme."
    fi

    # SDDM: the theme.conf targets whichever QML theme you use, so we only
    # print instructions instead of guessing where to install it.
    print_info "SDDM: to theme your login screen, copy system/sddm/theme.conf into"
    print_info "your SDDM theme's folder (e.g. /usr/share/sddm/themes/<name>/) and"
    print_info "system/sddm/elite_v2.png into its backgrounds/ directory."
    echo ""
}

# --- Phase 5: Multi-PC Interconnect - Optional ---
setup_interconnect() {
    echo -e "${MAGENTA}--- Step 4: Multi-PC Interconnect (Optional, requires sudo) ---${NC}"
    echo "Lets your machines find each other as <hostname>.local and enables"
    echo "SSH access + remote screen viewing between them (SUPER+R)."
    read -p "Enable SSH and network discovery on this machine? (y/n): " confirm
    if [[ $confirm == [yY] || $confirm == [yY][eE][sS] ]]; then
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

        # Parsec-style desktop streaming host (Sunshine)
        if command -v sunshine >/dev/null 2>&1; then
            read -p "Also enable the Sunshine streaming host on this machine? (y/n): " confirm_sun
            if [[ $confirm_sun == [yY] || $confirm_sun == [yY][eE][sS] ]]; then
                systemctl --user enable --now sunshine
                print_success "Sunshine enabled. Pair once from Moonlight on your other PC"
                print_info "(the PIN prompt lives at https://localhost:47990 on this machine)."
            fi
        fi

        print_success "Interconnect enabled."
        print_info "Final step (one time, per direction): run"
        print_info "    ssh-copy-id $USER@<other-pc-hostname>.local"
        print_info "so 'View Screen' and passwordless SSH work both ways."
    else
        print_warning "Skipping interconnect setup."
    fi
    echo ""
}

# --- Execution Flow ---
show_banner
check_aur_helper
install_packages
deploy_dotfiles
deploy_system_themes
setup_interconnect

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}   Setup complete! Welcome to Hyprland   ${NC}"
echo -e "${GREEN}========================================${NC}"
echo -e "${YELLOW}Note: Logout and log back into Hyprland to see the changes.${NC}"
echo -e "${YELLOW}Note: Monitoring is automatically detected, but you can customize it in ~/.config/hypr/hyprland.conf.${NC}"
