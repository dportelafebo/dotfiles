#!/usr/bin/env bash

# Change directory to the repository root where this script is located
cd "$(dirname "$0")"

# --- 1. Color Utilities & Styling ---
BOLD_BLUE='\033[1;34m'
BOLD_GREEN='\033[1;32m'
BOLD_YELLOW='\033[1;33m'
BOLD_RED='\033[1;31m'
NC='\033[0m' # No Color

# --- ASCII Welcome Banner ---
echo -e "${BOLD_BLUE}"
echo "======================================================"
echo "    🚀  dportelafebo's Interactive macOS Setup 🚀     "
echo "======================================================"
echo -e "${NC}"

# --- Setup Tracking Variables for Summary ---
SUCCESS_TASKS=()
SKIPPED_TASKS=()
FAILED_TASKS=()

log_success() { SUCCESS_TASKS+=("$1"); echo -e "${BOLD_GREEN}✓ $1${NC}\n"; }
log_skipped() { SKIPPED_TASKS+=("$1"); echo -e "${BOLD_YELLOW}⚠ $1 (Skipped)${NC}\n"; }
log_failed() { FAILED_TASKS+=("$1"); echo -e "${BOLD_RED}✗ $1 (Failed)${NC}\n"; }

# --- Confirm Utility ---
confirm() {
    local prompt="$1"
    local default="$2" # "Y" or "N"
    local response
    
    if [ "$default" = "Y" ]; then
        read -r -p "$prompt [Y/n]: " response
        response=${response:-Y}
    else
        read -r -p "$prompt [y/N]: " response
        response=${response:-N}
    fi
    
    if [[ "$response" =~ ^[Yy]$ ]]; then
        return 0
    else
        return 1
    fi
}

# --- 2. Internet Connectivity Check (Fail Fast) ---
echo -e "${BOLD_BLUE}🌐 Checking Internet connection...${NC}"
if ! curl -sfI https://github.com >/dev/null; then
    echo -e "${BOLD_RED}❌ Error: No internet connection detected. Please verify your network and try again.${NC}"
    exit 1
fi
echo -e "${BOLD_GREEN}✓ Connected to the Internet.${NC}\n"

# --- 3. Upfront Sudo Keep-Alive ---
echo -e "${BOLD_BLUE}🔑 Requesting administrator permissions up front...${NC}"
if sudo -v; then
    # Keep-alive: update existing sudo time stamp every 60 seconds
    while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &
    SUDO_PID=$!
    trap 'kill $SUDO_PID 2>/dev/null' EXIT
    echo -e "${BOLD_GREEN}✓ Sudo keep-alive active.${NC}\n"
else
    echo -e "${BOLD_YELLOW}⚠ Sudo access not granted. Some installations might prompt for password later.${NC}\n"
fi

# --- 4. Xcode Command Line Tools Check ---
echo -e "${BOLD_BLUE}🛠️ Checking Xcode Command Line Tools...${NC}"
if xcode-select -p &>/dev/null; then
    echo -e "${BOLD_GREEN}✓ Xcode Command Line Tools are already installed.${NC}\n"
else
    echo -e "${BOLD_YELLOW}⚠ Xcode Command Line Tools are missing.${NC}"
    echo -e "These tools are required for developer utilities like Homebrew and Git."
    if confirm "Would you like to trigger the installation of Xcode Command Line Tools?" "Y"; then
        xcode-select --install
        echo -e "${BOLD_BLUE}🔔 A macOS dialog has opened. Please complete the installer and press [ENTER] to continue...${NC}"
        read -r
        log_success "Xcode Command Line Tools installation triggered"
    else
        log_skipped "Xcode Command Line Tools"
    fi
fi

# --- 5. Install / Setup Homebrew ---
echo -e "${BOLD_BLUE}🍺 Checking Homebrew installation...${NC}"
if ! command -v brew &> /dev/null; then
    echo -e "Homebrew is a package manager for macOS, required for installing most of the dependencies in this setup."
    if confirm "Homebrew is missing. Would you like to install it now?" "Y"; then
        echo -e "${BOLD_BLUE}🍺 Installing Homebrew...${NC}"
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" || true
        # Source brew path for local execution in script
        if [ -f "/opt/homebrew/bin/brew" ]; then
            eval "$(/opt/homebrew/bin/brew shellenv)"
        fi
        log_success "Homebrew installed"
    else
        log_failed "Homebrew installation skipped (required for subsequent steps)"
    fi
else
    echo -e "${BOLD_GREEN}✓ Homebrew is already installed.${NC}\n"
fi

# Ensure brew is loaded in current shell environment
if command -v brew &>/dev/null; then
    eval "$(brew shellenv)"
elif [ -f "/opt/homebrew/bin/brew" ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
fi

# --- 5.5. Install Gum for Interactive UIs ---
if command -v brew &> /dev/null; then
    if ! command -v gum &> /dev/null; then
        echo -e "${BOLD_BLUE}📦 Installing 'gum' for interactive terminal menus...${NC}"
        brew install gum >/dev/null
    fi
fi

# --- 6. Install Brewfile CLI Utilities ---
if command -v brew &> /dev/null; then
    echo -e "${BOLD_BLUE}📦 Brewfile CLI Utilities${NC}"
    echo -e "This step installs essential command-line tools defined in your Brewfile."
    
    if command -v gum &> /dev/null; then
        echo -e "${BOLD_BLUE}🔍 Scanning Brewfile and installed packages...${NC}"
        
        # Build options for gum
        BREW_OPTIONS=()
        BREW_SELECTED=()
        
        # Ensure taps are installed first so brew info works if needed
        grep "^tap " "./Brewfile" | while read -r line; do
            tap_name=$(echo "$line" | cut -d'"' -f2)
            brew tap "$tap_name" &>/dev/null || true
        done
        
        while read -r line; do
            if [[ "$line" =~ ^(brew)\ \"([^\"]+)\" ]]; then
                pkg="${BASH_REMATCH[2]}"
                if brew list --formula | grep -q "^${pkg}\$"; then
                    BREW_OPTIONS+=("$pkg (Installed)")
                else
                    BREW_OPTIONS+=("$pkg")
                    BREW_SELECTED+=("$pkg")
                fi
            fi
        done < "./Brewfile"
        
        if [ ${#BREW_OPTIONS[@]} -gt 0 ]; then
            SELECTED_CSV=$(IFS=,; echo "${BREW_SELECTED[*]}")
            echo -e "${BOLD_YELLOW}Use Space to toggle, Enter to confirm.${NC}"
            CHOICES=$(printf "%s\n" "${BREW_OPTIONS[@]}" | gum choose --no-limit --header "Select CLI utilities to install:" --selected="$SELECTED_CSV")
            
            if [ -n "$CHOICES" ]; then
                echo -e "${BOLD_BLUE}📦 Installing selected utilities...${NC}"
                while read -r choice; do
                    clean_pkg="${choice% (Installed)}"
                    if [[ "$choice" == *" (Installed)"* ]]; then
                        echo -e "${BOLD_BLUE}🔄 Checking/Upgrading ${clean_pkg}...${NC}"
                        brew upgrade "$clean_pkg" 2>/dev/null || true
                        log_success "$clean_pkg upgraded/checked"
                    else
                        echo -e "${BOLD_BLUE}📥 Installing ${clean_pkg}...${NC}"
                        brew install "$clean_pkg" && log_success "$clean_pkg installed" || log_failed "$clean_pkg installation"
                    fi
                done <<< "$CHOICES"
            else
                log_skipped "CLI utilities installation (None selected)"
            fi
        else
            echo -e "${BOLD_YELLOW}No CLI utilities found in Brewfile.${NC}"
        fi
    else
        # Fallback if gum is missing
        if confirm "Would you like to install the suite of CLI utilities from the Brewfile?" "Y"; then
            echo -e "${BOLD_BLUE}📦 Running Homebrew bundle...${NC}"
            if brew bundle install --file="./Brewfile"; then
                log_success "Brewfile utilities installed"
            else
                log_failed "Brewfile bundle installation encountered errors"
            fi
        else
            log_skipped "Brewfile utilities installation"
        fi
    fi
else
    log_skipped "Brewfile utilities installation (no brew)"
fi

# --- 6.5. Ensure ~/.config is writable (fixes Atuin / XDG permission errors) ---
echo -e "${BOLD_BLUE}📁 Ensuring config directories are owned and writable...${NC}"
mkdir -p "$HOME/.config" "$HOME/.local/share" "$HOME/.local/share/atuin"

if [ -d "$HOME/.config" ]; then
    CONFIG_OWNER_UID="$(stat -f '%u' "$HOME/.config" 2>/dev/null || true)"
    if [ -n "$CONFIG_OWNER_UID" ] && [ "$CONFIG_OWNER_UID" != "$(id -u)" ]; then
        echo -e "${BOLD_YELLOW}⚠ ~/.config is not owned by $(whoami). Fixing ownership...${NC}"
        if sudo chown -R "$(whoami)" "$HOME/.config"; then
            log_success "~/.config ownership fixed"
        else
            log_failed "~/.config ownership fix (Atuin may fail until this is corrected)"
        fi
    fi
    chmod u+rwx "$HOME/.config" 2>/dev/null || true
fi

# If Atuin config isn't linked via stow yet, seed a writable directory so first shell init succeeds
if [ ! -e "$HOME/.config/atuin" ]; then
    mkdir -p "$HOME/.config/atuin"
    if [ -f "$HOME/dotfiles/atuin/config.toml" ] && [ ! -f "$HOME/.config/atuin/config.toml" ]; then
        cp "$HOME/dotfiles/atuin/config.toml" "$HOME/.config/atuin/config.toml"
    fi
fi
chmod -R u+rwX "$HOME/.config/atuin" "$HOME/.local/share/atuin" 2>/dev/null || true
echo -e "${BOLD_GREEN}✓ Config directories ready.${NC}\n"

# --- 6.6. Required Shell Integrations ---
if command -v brew &> /dev/null; then
    echo -e "${BOLD_BLUE}🐚 Verifying required shell integrations...${NC}"
    ensure_brew_formula() {
        local formula="$1"
        local description="$2"

        if brew list --formula "$formula" &>/dev/null; then
            echo -e "${BOLD_GREEN}✓ ${description} is installed.${NC}"
        else
            echo -e "${BOLD_BLUE}📥 Installing ${description}...${NC}"
            brew install "$formula" && log_success "${description} installed" || log_failed "${description} installation"
        fi
    }

    ensure_brew_formula "atuin" "Atuin shell history"
    ensure_brew_formula "direnv" "direnv shell hook"
    ensure_brew_formula "starship" "Starship prompt"
    ensure_brew_formula "zoxide" "zoxide smart cd"
    ensure_brew_formula "zsh-autosuggestions" "zsh-autosuggestions"
else
    log_skipped "Required shell integrations (no brew)"
fi

# --- 7. Interactive Cask (GUI App) Installer ---
if command -v brew &> /dev/null; then
    echo -e "${BOLD_BLUE}🖥️ GUI Applications Installer${NC}"
    
    if command -v gum &> /dev/null; then
        # Define Apps: cask_id|App Name|App File Name(s)
        APPS=(
            "ghostty|Ghostty|Ghostty"
            "obsidian|Obsidian|Obsidian"
            "google-chrome|Google Chrome|Google Chrome"
            "slack|Slack|Slack"
            "spotify|Spotify|Spotify"
            "zoom|Zoom|zoom.us"
            "sf-symbols|SF Symbols|SF Symbols,SF Symbols Beta"
            "raycast|Raycast|Raycast"
            "notion|Notion|Notion"
            "superhuman|Superhuman|Superhuman"
            "cursor|Cursor|Cursor"
            "linear|Linear|Linear"
            "codex|Codex|Codex"
            "notion-calendar|Notion Calendar|Notion Calendar"
            "docker-desktop|Docker Desktop|Docker"
        )
        
        GUI_OPTIONS=()
        GUI_SELECTED=()
        
        echo -e "${BOLD_BLUE}🔍 Scanning installed applications...${NC}"
        for app in "${APPS[@]}"; do
            cask_id=$(echo "$app" | cut -d'|' -f1)
            app_name=$(echo "$app" | cut -d'|' -f2)
            app_file=$(echo "$app" | cut -d'|' -f3)
            
            # Check if installed via brew cask or directory check
            is_installed=false
            if brew list --cask 2>/dev/null | grep -q "^${cask_id}\$"; then
                is_installed=true
            else
                IFS=',' read -ra FILES <<< "$app_file"
                for file in "${FILES[@]}"; do
                    if [ -d "/Applications/${file}.app" ] || [ -d "$HOME/Applications/${file}.app" ]; then
                        is_installed=true
                        break
                    fi
                done
            fi

            if [ "$is_installed" = true ]; then
                GUI_OPTIONS+=("${app_name} (Installed)")
            else
                GUI_OPTIONS+=("${app_name}")
                GUI_SELECTED+=("${app_name}")
            fi
        done
        
        SELECTED_CSV=$(IFS=,; echo "${GUI_SELECTED[*]}")
        echo -e "${BOLD_YELLOW}Use Space to toggle, Enter to confirm.${NC}"
        CHOICES=$(printf "%s\n" "${GUI_OPTIONS[@]}" | gum choose --no-limit --header "Select GUI Applications to install/reinstall:" --selected="$SELECTED_CSV")
        
        if [ -n "$CHOICES" ]; then
            while read -r choice; do
                clean_app="${choice% (Installed)}"
                
                # Find corresponding cask_id
                for app in "${APPS[@]}"; do
                    if [ "$(echo "$app" | cut -d'|' -f2)" = "$clean_app" ]; then
                        cask_id=$(echo "$app" | cut -d'|' -f1)
                        if [[ "$choice" == *" (Installed)"* ]]; then
                            echo -e "${BOLD_BLUE}📥 Reinstalling ${clean_app}...${NC}"
                            brew install --cask --force "$cask_id" && log_success "${clean_app} reinstalled" || log_failed "${clean_app} reinstallation"
                        else
                            echo -e "${BOLD_BLUE}📥 Installing ${clean_app}...${NC}"
                            brew install --cask "$cask_id" && log_success "${clean_app} installed" || log_failed "${clean_app} installation"
                        fi
                        break
                    fi
                done
            done <<< "$CHOICES"
            
            # Raycast special setup
            if echo "$CHOICES" | grep -q "Raycast"; then
                if [ ! -f ~/.config/raycast/.config_imported ] && [ -f ~/dotfiles/raycast/settings.rayconfig ]; then
                    if confirm "Would you like to import the saved Raycast configuration?" "Y"; then
                        open ~/dotfiles/raycast/settings.rayconfig
                        mkdir -p ~/.config/raycast
                        touch ~/.config/raycast/.config_imported
                        echo -e "${BOLD_YELLOW}🔔 Opened Raycast settings. Please enter your passphrase in the Raycast UI.${NC}"
                        read -r -p "Press [ENTER] once you have completed the import in Raycast..."
                        log_success "Raycast configuration import triggered"
                    fi
                fi
            fi

            # Docker Desktop first-run setup
            if echo "$CHOICES" | grep -q "Docker Desktop"; then
                if [ -d "/Applications/Docker.app" ]; then
                    if confirm "Would you like to open Docker Desktop to finish first-run setup?" "Y"; then
                        open -a Docker
                        echo -e "${BOLD_YELLOW}🔔 Docker Desktop opened. Accept the license, grant permissions if prompted, and wait until the engine is running.${NC}"
                        read -r -p "Press [ENTER] once Docker Desktop is set up and the whale icon shows it is running..."
                        if command -v docker &> /dev/null && docker info &>/dev/null; then
                            log_success "Docker Desktop is running"
                        else
                            echo -e "${BOLD_YELLOW}⚠ Docker CLI is installed but the engine may still be starting. You can verify later with: docker info${NC}"
                            log_success "Docker Desktop setup prompted"
                        fi
                    else
                        log_skipped "Docker Desktop first-run setup"
                    fi
                fi
            fi
        else
            log_skipped "GUI Applications installation"
        fi
    else
        # Fallback to older confirm behavior if gum is not available
        echo -e "The following applications are configured for installation: Ghostty, Obsidian, Google Chrome, Slack, Spotify, Zoom, SF Symbols, Raycast, Notion, Superhuman, Cursor, Linear, Codex, Notion Calendar, Docker Desktop."
        if confirm "Would you like to review and install GUI applications?" "Y"; then
            echo -e "${BOLD_BLUE}📥 Installing GUI apps...${NC}"
            brew install --cask ghostty obsidian google-chrome slack spotify zoom sf-symbols raycast notion superhuman cursor linear codex notion-calendar docker-desktop
            if [ -d "/Applications/Docker.app" ]; then
                if confirm "Would you like to open Docker Desktop to finish first-run setup?" "Y"; then
                    open -a Docker
                    echo -e "${BOLD_YELLOW}🔔 Docker Desktop opened. Accept the license, grant permissions if prompted, and wait until the engine is running.${NC}"
                    read -r -p "Press [ENTER] once Docker Desktop is set up and the whale icon shows it is running..."
                    if command -v docker &> /dev/null && docker info &>/dev/null; then
                        log_success "Docker Desktop is running"
                    else
                        echo -e "${BOLD_YELLOW}⚠ Docker CLI is installed but the engine may still be starting. You can verify later with: docker info${NC}"
                        log_success "Docker Desktop setup prompted"
                    fi
                else
                    log_skipped "Docker Desktop first-run setup"
                fi
            fi
        else
            log_skipped "GUI Applications installation"
        fi
    fi
else
    log_skipped "GUI Applications installation (no brew)"
fi

# --- 8. Zsh Plugins Installation & Updates ---
echo -e "${BOLD_BLUE}🐚 Setting up Zsh plugins...${NC}"
echo -e "This will install and configure helpful plugins for your shell:"
echo -e "  - zsh-autosuggestions (Fish-like autosuggestions based on history)"
echo -e "  - zsh-syntax-highlighting (Highlights commands as you type)"
if confirm "Would you like to install or update Zsh plugins?" "Y"; then
    mkdir -p ~/.zsh
    
    # Helper to Git clone or pull plugins
    setup_git_plugin() {
        local repo_url="$1"
        local target_dir="$2"
        local name="$3"
        
        if [ ! -d "$target_dir" ]; then
            echo -e "${BOLD_BLUE}Cloning ${name}...${NC}"
            if git clone "$repo_url" "$target_dir"; then
                log_success "${name} plugin installed"
            else
                log_failed "${name} plugin installation"
            fi
        else
            echo -e "${BOLD_GREEN}✓ ${name} already exists.${NC}"
            if confirm "Would you like to update ${name}?" "Y"; then
                echo -e "${BOLD_BLUE}Updating ${name}...${NC}"
                if git -C "$target_dir" pull; then
                    log_success "${name} plugin updated"
                else
                    log_failed "${name} plugin update"
                fi
            else
                log_skipped "${name} plugin update"
            fi
        fi
    }

    setup_git_plugin "https://github.com/zsh-users/zsh-autosuggestions" ~/.zsh/zsh-autosuggestions "zsh-autosuggestions"
    setup_git_plugin "https://github.com/zsh-users/zsh-syntax-highlighting.git" ~/.zsh/zsh-syntax-highlighting "zsh-syntax-highlighting"
else
    log_skipped "Zsh plugins setup"
fi

# --- 9. Tmux Plugin Manager & Plugin Automations ---
echo -e "${BOLD_BLUE}🔌 Setting up Tmux Plugin Manager (TPM)...${NC}"
echo -e "TPM manages plugins for Tmux. This step installs TPM and automatically fetches plugins defined in your .tmux.conf."
if confirm "Would you like to setup Tmux Plugin Manager and auto-install plugins?" "Y"; then
    mkdir -p ~/.tmux/plugins
    if [ ! -d ~/.tmux/plugins/tpm ]; then
        echo -e "${BOLD_BLUE}Cloning Tmux Plugin Manager...${NC}"
        if git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm; then
            log_success "Tmux Plugin Manager installed"
        else
            log_failed "Tmux Plugin Manager installation"
        fi
    else
        echo -e "${BOLD_GREEN}✓ Tmux Plugin Manager already installed.${NC}"
        if confirm "Would you like to update Tmux Plugin Manager?" "Y"; then
            if git -C ~/.tmux/plugins/tpm pull; then
                log_success "Tmux Plugin Manager updated"
            else
                log_failed "Tmux Plugin Manager update"
            fi
        else
            log_skipped "Tmux Plugin Manager update"
        fi
    fi

    # We will trigger the actual plugin installation later, after configurations are linked and SSH keys are active
    SETUP_TMUX_PLUGINS=true
else
    log_skipped "Tmux Plugin Manager setup"
fi

# --- 10. Link Configurations (Stow & Conflict Handling) ---
echo -e "${BOLD_BLUE}🔗 Linking configurations...${NC}"
echo -e "This step uses GNU Stow to symlink configurations from ~/dotfiles to your home directory."
echo -e "It will safely check for conflicts before linking your Zsh profile, Tmux config, and others."
if confirm "Would you like to symlink configurations now?" "Y"; then
    mkdir -p ~/.config
    DOTFILES_BACKUP_STAMP=$(date +"%Y%m%d_%H%M%S")
    DOTFILES_BACKUP_ROOT="$HOME/.dotfiles-backups/$DOTFILES_BACKUP_STAMP"

    backup_existing_path() {
        local path="$1"
        local relative_path="${path#$HOME/}"
        local backup_path

        if [ "$relative_path" = "$path" ]; then
            relative_path="$(basename "$path")"
        fi

        backup_path="$DOTFILES_BACKUP_ROOT/$relative_path"
        mkdir -p "$(dirname "$backup_path")"
        echo "Backing up $path to $backup_path"
        mv "$path" "$backup_path"
    }

    # Stow simulation to dry-run conflicts
    echo -e "${BOLD_BLUE}🔍 Simulating stow configuration to check for conflicts...${NC}"
    STOW_CONFLICTS=$(stow --simulate . 2>&1 | grep "conflict" || true)

    if [ -n "$STOW_CONFLICTS" ]; then
        echo -e "${BOLD_YELLOW}⚠️  GNU Stow conflicts detected:${NC}"
        echo "$STOW_CONFLICTS"
        if confirm "Would you like to automatically resolve conflicts by backing up existing files?" "Y"; then
            # Parse conflict targets and move them out of the way
            echo "$STOW_CONFLICTS" | while read -r line; do
                # Extract file path from conflict output
                conflict_path=$(echo "$line" | grep -oE "conflict:.*" | cut -d' ' -f2-)
                if [ -n "$conflict_path" ]; then
                    full_conflict_path="$HOME/.config/$conflict_path"
                    if [ -e "$full_conflict_path" ] || [ -L "$full_conflict_path" ]; then
                        backup_existing_path "$full_conflict_path"
                    fi
                fi
            done
            stow . && log_success "Stow configurations linked" || log_failed "Stow configurations linking"
        else
            echo -e "${BOLD_RED}⚠ Stow configurations skipped due to unresolved conflicts.${NC}"
            log_failed "Stow configurations skipped (unresolved conflicts)"
        fi
    else
        stow . && log_success "Stow configurations linked" || log_failed "Stow configurations linking"
    fi

    # Manual Symlinks with Conflict Resolution (b/o/s)
    safe_symlink() {
        local src="$1"
        local dest="$2"
        local name="$3"
        
        if [ -e "$dest" ] || [ -L "$dest" ]; then
            # Check if it already points to correct target
            if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
                echo -e "${BOLD_GREEN}✓ Symlink already correct: $dest -> $src${NC}"
                log_success "$name symlink matched"
                return 0
            fi
            
            echo -e "${BOLD_YELLOW}⚠️  Conflict: Path $dest already exists.${NC}"
            read -r -p "Select action for $dest - [b]ackup & replace, [o]verwrite, [s]kip: " action
            case "$action" in
                [bB])
                    backup_existing_path "$dest"
                    ln -s "$src" "$dest"
                    if [ "$name" = "Zsh profile" ] && [ ! -f "$HOME/.zshrc.local" ]; then
                        touch "$HOME/.zshrc.local"
                        echo "Created $HOME/.zshrc.local for machine-local Zsh customizations."
                    fi
                    log_success "$name symlink linked (with backup)"
                    ;;
                [oO])
                    echo "Overwriting $dest..."
                    rm -rf "$dest"
                    ln -s "$src" "$dest"
                    log_success "$name symlink linked (overwritten)"
                    ;;
                *)
                    echo "Skipping link for $dest."
                    log_skipped "$name symlink"
                    ;;
            esac
        else
            ln -s "$src" "$dest"
            log_success "$name symlink linked"
        fi
    }

    safe_symlink "$HOME/dotfiles/zshrc/.zshrc" "$HOME/.zshrc" "Zsh profile"
    safe_symlink "$HOME/dotfiles/tmux/tmux.conf" "$HOME/.tmux.conf" "Tmux config"

    # Create .zshenv for uv path if missing
    if [ ! -f ~/.zshenv ]; then
        echo 'export PATH="$HOME/.local/bin:$PATH"' > ~/.zshenv
        log_success ".zshenv generated"
    else
        log_skipped ".zshenv - already exists"
    fi
else
    log_skipped "Symlinking configurations"
fi

# --- 11. Optional Git Global Identity Setup ---
echo -e "${BOLD_BLUE}👤 Checking Git configuration...${NC}"
echo -e "This step helps you set up the global name and email associated with your Git commits."
if confirm "Would you like to review/setup your Git global identity?" "N"; then
    GIT_NAME=$(git config --global user.name || true)
    GIT_EMAIL=$(git config --global user.email || true)
    
    if [ -n "$GIT_NAME" ]; then
        echo -e "${BOLD_GREEN}Git user.name currently set to: $GIT_NAME${NC}"
    fi
    if confirm "Would you like to set/change your Git user.name?" "N"; then
        read -r -p "Enter Git User Name: " new_git_name
        git config --global user.name "$new_git_name"
        log_success "Git user.name set to $new_git_name"
    else
        log_skipped "Git user.name configuration"
    fi

    if [ -n "$GIT_EMAIL" ]; then
        echo -e "${BOLD_GREEN}Git user.email currently set to: $GIT_EMAIL${NC}"
    fi
    if confirm "Would you like to set/change your Git user.email?" "N"; then
        read -r -p "Enter Git User Email: " new_git_email
        git config --global user.email "$new_git_email"
        log_success "Git user.email set to $new_git_email"
    else
        log_skipped "Git user.email configuration"
    fi
else
    log_skipped "Git configuration check"
fi

# --- 12. SSH Key Checker & Generator ---
echo -e "${BOLD_BLUE}🔑 Checking SSH Key...${NC}"
if [ -z "$(find ~/.ssh -type f -name "id_*" 2>/dev/null)" ]; then
    echo -e "${BOLD_YELLOW}⚠ No SSH keys found in ~/.ssh/${NC}"
    echo -e "An SSH key allows you to securely authenticate with services like GitHub without typing your password."
    if confirm "Would you like to generate a secure SSH Ed25519 key now?" "Y"; then
        read -r -p "Enter email for SSH Key comment: " ssh_email
        ssh-keygen -t ed25519 -C "$ssh_email" -f ~/.ssh/id_ed25519
        echo -e "${BOLD_GREEN}✓ SSH Key generated at ~/.ssh/id_ed25519${NC}"
        echo -e "${BOLD_BLUE}Here is your public key. Please add it to GitHub (https://github.com/settings/keys):${NC}"
        echo -e "${BOLD_YELLOW}"
        cat ~/.ssh/id_ed25519.pub
        echo -e "${NC}"
        read -r -p "Press [ENTER] once you have added it to GitHub to continue..."
        log_success "SSH key generated"
    else
        log_skipped "SSH key generation"
    fi
else
    echo -e "${BOLD_GREEN}✓ Existing SSH key(s) detected.${NC}\n"
fi

# --- 12.5. Tmux Plugin Auto-Installation ---
if [ "$SETUP_TMUX_PLUGINS" = true ]; then
    if [ -f ~/.tmux/plugins/tpm/bin/install_plugins ]; then
        echo -e "${BOLD_BLUE}🔌 Auto-installing configured Tmux plugins...${NC}"
        echo -e "Please ensure your SSH key is added to GitHub if you are installing private plugins."
        if ~/.tmux/plugins/tpm/bin/install_plugins &>/dev/null; then
            log_success "Tmux plugins auto-installed successfully"
        else
            log_failed "Tmux plugins auto-installation"
        fi
    fi
fi

# --- 13. Runtime Environments Init ---
echo -e "${BOLD_BLUE}⚙️ Initializing development runtimes...${NC}"
echo -e "This will set up the default versions for your development environments:"
echo -e "  - Node.js LTS (using fnm)"
echo -e "  - Python 3.12 (using uv)"
if confirm "Would you like to setup FNM (Node.js) and UV (Python) runtime environments?" "Y"; then
    # FNM (Node.js)
    if command -v fnm &> /dev/null; then
        eval "$(fnm env --use-on-cd)"
        if fnm install --lts; then
            fnm use lts-latest
            log_success "Node.js LTS configured"
        else
            log_failed "Node.js LTS installation"
        fi
    else
        log_skipped "Node.js (fnm not installed)"
    fi

    # UV (Python)
    if command -v uv &> /dev/null; then
        if uv python install 3.12; then
            log_success "Python 3.12 configured"
        else
            log_failed "Python 3.12 installation"
        fi
    else
        log_skipped "Python 3.12 (uv not installed)"
    fi
else
    log_skipped "Development runtime configuration"
fi

# --- 14. Install Assistant CLIs ---
echo -e "${BOLD_BLUE}🤖 Checking Developer Assistant CLIs...${NC}"
echo -e "This step lets you choose which coding agent CLIs to install:"
echo -e "  - Claude Code (claude)"
echo -e "  - OpenCode (opencode)"
echo -e "  - Antigravity (agy)"
echo -e "  - Cursor Agent CLI (agent)"

is_agent_installed() {
    case "$1" in
        claude)
            command -v claude &>/dev/null
            ;;
        opencode)
            command -v opencode &>/dev/null || [ -f "$HOME/.opencode/bin/opencode" ]
            ;;
        agy)
            command -v agy &>/dev/null || [ -f "$HOME/.local/bin/agy" ]
            ;;
        cursor)
            command -v agent &>/dev/null || [ -f "$HOME/.local/bin/agent" ]
            ;;
        *)
            return 1
            ;;
    esac
}

install_agent_cli() {
    local agent="$1"

    case "$agent" in
        "Claude Code")
            if is_agent_installed claude; then
                echo -e "${BOLD_GREEN}✓ Claude Code already installed.${NC}"
                log_skipped "Claude Code CLI"
            else
                echo -e "${BOLD_BLUE}Downloading Claude Code CLI...${NC}"
                if curl -fsSL https://claude.ai/install.sh | bash; then
                    log_success "Claude Code CLI installed"
                else
                    log_failed "Claude Code CLI installation"
                fi
            fi
            ;;
        "OpenCode")
            if is_agent_installed opencode; then
                echo -e "${BOLD_GREEN}✓ OpenCode already installed.${NC}"
                log_skipped "OpenCode CLI"
            else
                echo -e "${BOLD_BLUE}Downloading OpenCode CLI...${NC}"
                if curl -fsSL https://opencode.ai/install | bash; then
                    log_success "OpenCode CLI installed"
                else
                    log_failed "OpenCode CLI installation"
                fi
            fi
            ;;
        "Antigravity")
            if is_agent_installed agy; then
                echo -e "${BOLD_GREEN}✓ Antigravity CLI already installed.${NC}"
                log_skipped "Antigravity CLI"
            else
                echo -e "${BOLD_BLUE}Downloading Antigravity CLI...${NC}"
                if curl -fsSL https://antigravity.google/cli/install.sh | bash; then
                    log_success "Antigravity CLI installed"
                else
                    log_failed "Antigravity CLI installation"
                fi
            fi
            ;;
        "Cursor")
            if is_agent_installed cursor; then
                echo -e "${BOLD_GREEN}✓ Cursor Agent CLI already installed.${NC}"
                log_skipped "Cursor Agent CLI"
            else
                echo -e "${BOLD_BLUE}Downloading Cursor Agent CLI...${NC}"
                if curl https://cursor.com/install -fsS | bash; then
                    log_success "Cursor Agent CLI installed"
                else
                    log_failed "Cursor Agent CLI installation"
                fi
            fi
            ;;
    esac
}

if confirm "Would you like to choose coding agent CLIs to install?" "Y"; then
    if command -v gum &> /dev/null; then
        AGENT_OPTIONS=()
        AGENT_SELECTED=()

        for agent in "Claude Code" "OpenCode" "Antigravity" "Cursor"; do
            case "$agent" in
                "Claude Code") agent_key="claude" ;;
                "OpenCode") agent_key="opencode" ;;
                "Antigravity") agent_key="agy" ;;
                "Cursor") agent_key="cursor" ;;
            esac

            if is_agent_installed "$agent_key"; then
                AGENT_OPTIONS+=("$agent (Installed)")
            else
                AGENT_OPTIONS+=("$agent")
                AGENT_SELECTED+=("$agent")
            fi
        done

        SELECTED_CSV=$(IFS=,; echo "${AGENT_SELECTED[*]}")
        echo -e "${BOLD_YELLOW}Use Space to toggle, Enter to confirm.${NC}"
        CHOICES=$(printf "%s\n" "${AGENT_OPTIONS[@]}" | gum choose --no-limit --header "Select coding agent CLIs to install:" --selected="$SELECTED_CSV")

        if [ -n "$CHOICES" ]; then
            while read -r choice; do
                clean_agent="${choice% (Installed)}"
                install_agent_cli "$clean_agent"
            done <<< "$CHOICES"
        else
            log_skipped "Coding agent CLIs installation (None selected)"
        fi
    else
        for agent in "Claude Code" "OpenCode" "Antigravity" "Cursor"; do
            if confirm "Would you like to install/verify ${agent}?" "Y"; then
                install_agent_cli "$agent"
            else
                log_skipped "${agent} CLI"
            fi
        done
    fi
else
    log_skipped "Coding agent CLIs setup"
fi

# --- 15. Final Installation Summary Dashboard ---
echo -e "${BOLD_BLUE}"
echo "======================================================"
echo "          🏁  Installation Dashboard Summary 🏁        "
echo "======================================================"
echo -e "${NC}"

if [ ${#SUCCESS_TASKS[@]} -gt 0 ]; then
    echo -e "${BOLD_GREEN}🟢 Successful Actions:${NC}"
    for task in "${SUCCESS_TASKS[@]}"; do
        echo "  - $task"
    done
fi

if [ ${#SKIPPED_TASKS[@]} -gt 0 ]; then
    echo -e "${BOLD_YELLOW}🟡 Skipped Actions:${NC}"
    for task in "${SKIPPED_TASKS[@]}"; do
        echo "  - $task"
    done
fi

if [ ${#FAILED_TASKS[@]} -gt 0 ]; then
    echo -e "${BOLD_RED}🔴 Failed Actions (Check logs):${NC}"
    for task in "${FAILED_TASKS[@]}"; do
        echo "  - $task"
    done
fi
echo ""

# Font reminder check
if fc-list : family 2>/dev/null | grep -iq "JetBrainsMono"; then
    echo -e "${BOLD_YELLOW}🔔 Font Reminder: Please make sure your terminal settings (e.g. Ghostty) are configured to use 'JetBrainsMono Nerd Font' for icons to load properly.${NC}"
fi

echo -e "${BOLD_GREEN}🎉 Setup sequence completed!${NC}\n"

# --- 16. Shell Reload & Syntax Check ---
if [ -f ~/.zshrc ]; then
    if confirm "Would you like to validate and reload your Zsh shell profile now?" "Y"; then
        echo -e "${BOLD_BLUE}🔍 Validating ~/.zshrc syntax...${NC}"
        if zsh -n ~/.zshrc; then
            echo -e "${BOLD_GREEN}✓ ~/.zshrc syntax is valid.${NC}"
            echo -e "${BOLD_BLUE}🚀 Reloading shell profile...${NC}"
            exec zsh
        else
            echo -e "${BOLD_RED}❌ Error: ~/.zshrc has syntax errors. Postponing reload to prevent terminal lockup.${NC}"
            log_failed "Zsh shell reload (invalid syntax)"
        fi
    fi
fi
