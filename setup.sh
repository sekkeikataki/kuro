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
        COMPONENTS=("hypr" "rofi" "waybar" "swaync" "wlogout")
        
        for COMP in "${COMPONENTS[@]}"; do
            TARGET="$CONFIG_DIR/$COMP"
            # If the folder already exists, we back it up instead of deleting it.
            if [ -d "$TARGET" ]; then
                BACKUP="${TARGET}_backup_$(date +%Y%m%d_%H%M%S)"
                print_warning "$TARGET already exists. Creating a backup at $BACKUP"
                mv "$TARGET" "$BACKUP"
            fi
            print_info "Copying $COMP configuration..."
            cp -r "$DOTFILES_DIR/$COMP" "$CONFIG_DIR/"
        done
        
        # Make sure all scripts can actually run
        print_info "Setting executable permissions for custom scripts..."
        chmod +x "$CONFIG_DIR/hypr/scripts/"*.sh 2>/dev/null
        chmod +x "$CONFIG_DIR/rofi/scripts/"*.sh 2>/dev/null
        
        print_success "Configurations have been successfully deployed."
    else
        print_warning "Skipping configuration deployment."
    fi
    echo ""
}

# --- Execution Flow ---
show_banner
check_aur_helper
install_packages
deploy_dotfiles

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}   Setup complete! Welcome to Hyprland   ${NC}"
echo -e "${GREEN}========================================${NC}"
echo -e "${YELLOW}Note: Logout and log back into Hyprland to see the changes.${NC}"
echo -e "${YELLOW}Note: Monitoring is automatically detected, but you can customize it in ~/.config/hypr/hyprland.conf.${NC}"
