#!/bin/bash

# --- Antigravity Release Sync Script ---
# This script automates the process of sanitizing local configs and pushing them to the release repo.

RELEASE_DIR="$HOME/hyprland-config-release"
DOTFILES_DIR="$RELEASE_DIR/dotfiles/.config"
SOURCE_DIR="$HOME/.config"
# Note: You can set GITHUB_TOKEN in your environment or pass it as an argument
PAT="${1:-$GITHUB_TOKEN}"

# --- Colors ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# --- Functions ---
print_info() { echo -e "${BLUE}INFO: $1${NC}"; }
print_success() { echo -e "${GREEN}SUCCESS: $1${NC}"; }
print_error() { echo -e "${RED}ERROR: $1${NC}"; }
print_warning() { echo -e "${YELLOW}WARNING: $1${NC}"; }

# --- Sanitization & Sync ---
sync_configs() {
    print_info "Syncing and sanitizing configurations..."
    
    COMPONENTS=("hypr" "rofi" "waybar" "swaync" "wlogout")
    
    mkdir -p "$DOTFILES_DIR"
    
    for COMP in "${COMPONENTS[@]}"; do
        if [ -d "$SOURCE_DIR/$COMP" ]; then
            # Sync to release dir
            rm -rf "$DOTFILES_DIR/$COMP"
            cp -r "$SOURCE_DIR/$COMP" "$DOTFILES_DIR/"
            
            # Sanitize wlogout paths specifically
            if [ "$COMP" == "wlogout" ]; then
                [ -f "$DOTFILES_DIR/wlogout/style.css" ] && sed -i "s|$HOME/|~/|g" "$DOTFILES_DIR/wlogout/style.css"
            fi
            
            # General sanitization (replace user home with ~)
            find "$DOTFILES_DIR/$COMP" -type f -not -path '*/.*' -exec sed -i "s|$HOME/|~/|g" {} + 2>/dev/null
        fi
    done
    print_success "Sync and sanitization complete."
}

# --- Security Check ---
security_check() {
    print_info "Running security scan..."
    # Check for hardcoded username (excluding .git and README)
    USER_NAME=$(whoami)
    LEAKS=$(grep -rI "$USER_NAME" "$RELEASE_DIR" --exclude-dir=".git" --exclude="README.md" --exclude="setup.sh" --exclude="release_sync.sh")
    if [ ! -z "$LEAKS" ]; then
        print_error "Security leak detected! Hardcoded paths found in files:"
        echo "$LEAKS"
        exit 1
    fi
    
    # Check for passwords/keys (basic check)
    SENSITIVE=$(grep -rIiE "password|key|token" "$RELEASE_DIR" --exclude-dir=".git" | grep -vE "keybind|keybinds|hint|README|setup.sh|rofi/scripts/keybinds.sh|swaync/config.json|media_osd.sh")
    if [ ! -z "$SENSITIVE" ]; then
        print_warning "Possible sensitive information detected. Please review manually:"
        echo "$SENSITIVE"
    fi
    
    print_success "Security scan passed."
}

# --- Git Push ---
push_to_github() {
    print_info "Preparing git commit..."
    cd "$RELEASE_DIR" || exit
    git add .
    
    # Check if there are changes
    if git diff-index --quiet HEAD --; then
        print_info "No changes to push."
        exit 0
    fi
    
    COMMIT_MSG="Update: Automated sync by Antigravity on $(date +'%Y-%m-%d %H:%M')"
    git commit -m "$COMMIT_MSG"
    
    print_info "Pushing to GitHub..."
    
    if [ -n "$PAT" ]; then
        # Use PAT for push
        REMOTE_URL="https://sekkeikataki:${PAT}@github.com/sekkeikataki/hyprland-config-release.git"
        git push "$REMOTE_URL" main
    else
        # Try normal push
        git push origin main
    fi
    
    if [ $? -eq 0 ]; then
        print_success "Changes pushed to GitHub successfully!"
    else
        print_error "Push failed. Check your connection or credentials."
        exit 1
    fi
}

# --- Main ---
sync_configs
security_check
push_to_github
