#!/bin/bash
# ==============================================================================
# Automated Release Sync Script
# Purpose: This script takes your local configs, hides your personal data,
#          and pushes them to your public/private GitHub repository.
# ==============================================================================

# --- Path Configuration ---
RELEASE_DIR="$HOME/hyprland-config-release"  # Where your GitHub repo is located
DOTFILES_DIR="$RELEASE_DIR/dotfiles/.config" # Where configs are stored in the repo
SOURCE_DIR="$HOME/.config"                   # Where your actual system configs live

# GitHub Authentication (uses a Personal Access Token)
PAT="${1:-$GITHUB_TOKEN}"

# --- Color Definitions ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# --- Utility Functions ---
print_info() { echo -e "${BLUE}INFO: $1${NC}"; }
print_success() { echo -e "${GREEN}SUCCESS: $1${NC}"; }
print_error() { echo -e "${RED}ERROR: $1${NC}"; }
print_warning() { echo -e "${YELLOW}WARNING: $1${NC}"; }

# --- Step 1: Sync & Sanitization ---
# This part copies your configs and replaces your username with '~' for privacy.
sync_configs() {
    print_info "Starting synchronization and sanitization..."
    
    COMPONENTS=("hypr" "rofi" "waybar" "swaync" "wlogout")
    mkdir -p "$DOTFILES_DIR"
    
    for COMP in "${COMPONENTS[@]}"; do
        if [ -d "$SOURCE_DIR/$COMP" ]; then
            # 1. Clear the old version in the repo
            rm -rf "$DOTFILES_DIR/$COMP"
            # 2. Copy the fresh version from your system
            cp -r "$SOURCE_DIR/$COMP" "$DOTFILES_DIR/"
            
            # 3. Privacy Scan: Replace '/home/yourname/' with '~/' in all files.
            # This makes sure people can use the config without having your exact username.
            find "$DOTFILES_DIR/$COMP" -type f -not -path '*/.*' -exec sed -i "s|$HOME/|~/|g" {} + 2>/dev/null
        fi
    done
    print_success "Configs have been synced and anonymized."
}

# --- Step 2: Security Audit ---
# This part scans the files for anything that looks like a password or personal name.
security_check() {
    print_info "Running a security scan to prevent leaks..."
    
    # 1. Search for your system username
    USER_NAME=$(whoami)
    LEAKS=$(grep -rI "$USER_NAME" "$RELEASE_DIR" --exclude-dir=".git" --exclude="README.md" --exclude="setup.sh" --exclude="release_sync.sh")
    if [ ! -z "$LEAKS" ]; then
        print_error "CRITICAL: Your username was found inside the configs! Please fix these files before pushing:"
        echo "$LEAKS"
        exit 1
    fi
    
    # 2. Search for words like 'password', 'token', or 'key'
    # We ignore normal words like 'keybind' or 'keybinds'.
    SENSITIVE=$(grep -rIiE "password|key|token" "$RELEASE_DIR" --exclude-dir=".git" | grep -vE "keybind|keybinds|hint|README|setup.sh|rofi/scripts/keybinds.sh|swaync/config.json|media_osd.sh")
    if [ ! -z "$SENSITIVE" ]; then
        print_warning "Review required: Possible sensitive information found:"
        echo "$SENSITIVE"
    fi
    
    print_success "Security scan finished."
}

# --- Step 3: Git Push ---
# This part actually sends the changes to GitHub.
push_to_github() {
    print_info "Preparing the GitHub commit..."
    cd "$RELEASE_DIR" || exit
    git add .
    
    # Only proceed if something actually changed
    if git diff-index --quiet HEAD --; then
        print_info "Nothing has changed. No push needed."
        exit 0
    fi
    
    # Create a generic commit message with the date and time
    COMMIT_MSG="Update: Automated synchronization on $(date +'%Y-%m-%d %H:%M')"
    git commit -m "$COMMIT_MSG"
    
    print_info "Uploading changes to GitHub..."
    
    if [ -n "$PAT" ]; then
        # If we have a token, use it to log in automatically.
        REMOTE_URL="https://sekkeikataki:${PAT}@github.com/sekkeikataki/hyprland-config-release.git"
        git push "$REMOTE_URL" main
    else
        # Otherwise, try a normal push (might ask for password).
        git push origin main
    fi
    
    if [ $? -eq 0 ]; then
        print_success "GitHub has been updated successfully!"
    else
        print_error "GitHub upload failed. Check your internet or token."
        exit 1
    fi
}

# --- Main Execution ---
sync_configs
security_check
push_to_github
