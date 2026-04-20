#!/bin/bash

# --- Colors ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# --- ASCII Banner ---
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
    echo -e "  ${CYAN}Developed by: Antigravity AI${NC}"
    echo ""
}

# --- Functions ---
print_success() { echo -e "${GREEN}SUCCESS: $1${NC}"; }
print_error() { echo -e "${RED}ERROR: $1${NC}"; }
print_warning() { echo -e "${YELLOW}WARNING: $1${NC}"; }
print_info() { echo -e "${BLUE}INFO: $1${NC}"; }

# --- Check AUR Helper ---
check_aur_helper() {
    if command -v yay >/dev/null 2>&1; then
        AUR_HELPER="yay"
    elif command -v paru >/dev/null 2>&1; then
        AUR_HELPER="paru"
    else
        print_error "No AUR helper (yay/paru) found. Please install one first."
        exit 1
    fi
    print_info "Using $AUR_HELPER as AUR helper."
}

# --- Install Packages ---
install_packages() {
    echo -e "${MAGENTA}--- Package Installation ---${NC}"
    read -p "Do you want to install required packages? (y/n): " confirm
    if [[ $confirm == [yY] || $confirm == [yY][eE][sS] ]]; then
        print_info "Reading packages.txt..."
        PACKAGES=$(grep -v '^#' packages.txt | xargs)
        echo -e "${CYAN}Installing: $PACKAGES${NC}"
        $AUR_HELPER -S --needed $PACKAGES
        print_success "Packages installed."
    else
        print_warning "Skipping package installation."
    fi
    echo ""
}

# --- Deploy Dotfiles ---
deploy_dotfiles() {
    echo -e "${MAGENTA}--- Dotfiles Deployment ---${NC}"
    read -p "Do you want to deploy the configurations to ~/.config? (y/n): " confirm
    if [[ $confirm == [yY] || $confirm == [yY][eE][sS] ]]; then
        CONFIG_DIR="$HOME/.config"
        DOTFILES_DIR="$(pwd)/dotfiles/.config"
        
        # Components to install
        COMPONENTS=("hypr" "rofi" "waybar" "swaync" "wlogout")
        
        for COMP in "${COMPONENTS[@]}"; do
            TARGET="$CONFIG_DIR/$COMP"
            if [ -d "$TARGET" ]; then
                BACKUP="${TARGET}_backup_$(date +%Y%m%d_%H%M%S)"
                print_warning "$TARGET already exists. Backing up to $BACKUP"
                mv "$TARGET" "$BACKUP"
            fi
            print_info "Deploying $COMP..."
            cp -r "$DOTFILES_DIR/$COMP" "$CONFIG_DIR/"
        done
        
        # Ensure scripts are executable
        print_info "Setting executable permissions for scripts..."
        chmod +x "$CONFIG_DIR/hypr/scripts/"*.sh 2>/dev/null
        chmod +x "$CONFIG_DIR/rofi/scripts/"*.sh 2>/dev/null
        
        print_success "Dotfiles deployed."
    else
        print_warning "Skipping dotfile deployment."
    fi
    echo ""
}

# --- Main ---
show_banner
check_aur_helper
install_packages
deploy_dotfiles

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}   Setup complete! Enjoy your desktop!   ${NC}"
echo -e "${GREEN}========================================${NC}"
echo -e "${YELLOW}Note: Restart Hyprland to apply all changes.${NC}"
echo -e "${YELLOW}Note: Monitoring is automatically detected, but you can customize it in ~/.config/hypr/hyprland.conf.${NC}"
