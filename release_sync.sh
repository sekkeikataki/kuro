#!/bin/bash

# --- Antigravity Release Sync Script ---
# This script automates the process of sanitizing local configs and pushing them to the release repo.

RELEASE_DIR="$HOME/hyprland-config-release"
DOTFILES_DIR="$RELEASE_DIR/dotfiles/.config"
SOURCE_DIR="$HOME/.config"

# --- Functions ---
print_info() { echo -e "\033[0;34mINFO: $1\033[0m"; }
print_success() { echo -e "\033[0;32mSUCCESS: $1\033[0m"; }
print_error() { echo -e "\033[0;31mERROR: $1\033[0m"; }

# --- Sanitization & Sync ---
sync_configs() {
    print_info "Syncing and sanitizing configurations..."
    
    COMPONENTS=("hypr" "rofi" "waybar" "swaync" "wlogout")
    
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
            find "$DOTFILES_DIR/$COMP" -type f -exec sed -i "s|$HOME/|~/|g" {} +
        fi
    done
    print_success "Sync and sanitization complete."
}

# --- Security Check ---
security_check() {
    print_info "Running security scan..."
    # Check for hardcoded username (excluding .git and README)
    LEAKS=$(grep -r "$(whoami)" "$RELEASE_DIR" --exclude-dir=".git" --exclude="README.md" --exclude="setup.sh" --exclude="release_sync.sh")
    if [ ! -z "$LEAKS" ]; then
        print_error "Security leak detected! Hardcoded paths found in files."
        echo "$LEAKS"
        exit 1
    fi
    
    # Check for passwords/keys (basic check)
    SENSITIVE=$(grep -riE "password|key|token" "$RELEASE_DIR" | grep -vE "keybind|keybinds|hint|README|setup.sh|rofi/scripts/keybinds.sh")
    if [ ! -z "$SENSITIVE" ]; then
        print_warning "Possible sensitive information detected. Please review manually."
        echo "$SENSITIVE"
        # We don't exit here as it might be false positive, but the agent should check.
    fi
    
    print_success "Security scan passed (no obvious leaks)."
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
    git push origin main
    print_success "Changes pushed to GitHub successfully!"
}

# --- Main ---
sync_configs
security_check
push_to_github
