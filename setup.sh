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

# --- 6. Install Brewfile CLI Utilities ---
if command -v brew &> /dev/null; then
    echo -e "${BOLD_BLUE}📦 Brewfile CLI Utilities${NC}"
    echo -e "This step installs essential command-line tools defined in your Brewfile (e.g., git, stow, fnm, uv, etc.)."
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
else
    log_skipped "Brewfile utilities installation (no brew)"
fi

# --- 7. Interactive Cask (GUI App) Installer ---
if command -v brew &> /dev/null; then
    echo -e "${BOLD_BLUE}🖥️ GUI Applications Installer${NC}"
    echo -e "The following applications are configured for installation:"
    echo -e "  - Ghostty (Terminal)"
    echo -e "  - Obsidian (Notes)"
    echo -e "  - Google Chrome (Browser)"
    echo -e "  - Slack (Communication)"
    echo -e "  - Spotify (Music)"
    echo -e "  - Zoom (Video Conferencing)"
    echo -e "  - SF Symbols (Apple Icons)"
    echo -e "  - Raycast (Launcher)"
    if confirm "Would you like to review and install GUI applications?" "Y"; then
        
        prompt_and_install_cask() {
            local cask_id="$1"
            local app_name="$2"
            local app_path="/Applications/${app_name}.app"
            local user_app_path="$HOME/Applications/${app_name}.app"
            
            if [ -d "$app_path" ] || [ -d "$user_app_path" ]; then
                echo -e "${BOLD_GREEN}✓ ${app_name} is already installed.${NC}"
                if confirm "Would you like to force reinstall ${app_name}?" "N"; then
                    echo -e "${BOLD_BLUE}📥 Reinstalling ${app_name}...${NC}"
                    brew install --cask --force "$cask_id" && log_success "${app_name} reinstalled" || log_failed "${app_name} reinstallation"
                else
                    log_skipped "${app_name} (already installed)"
                fi
            else
                if confirm "Would you like to install ${app_name}?" "Y"; then
                    echo -e "${BOLD_BLUE}📥 Installing ${app_name}...${NC}"
                    brew install --cask "$cask_id" && log_success "${app_name} installed" || log_failed "${app_name} installation"
                else
                    log_skipped "${app_name}"
                fi
            fi
        }

        prompt_and_install_cask "ghostty" "Ghostty"
        prompt_and_install_cask "obsidian" "Obsidian"
        prompt_and_install_cask "google-chrome" "Google Chrome"
        prompt_and_install_cask "slack" "Slack"
        prompt_and_install_cask "spotify" "Spotify"

        # Zoom check (zoom.us.app)
        if [ -d "/Applications/zoom.us.app" ] || [ -d "$HOME/Applications/zoom.us.app" ]; then
            echo -e "${BOLD_GREEN}✓ Zoom is already installed.${NC}"
            if confirm "Would you like to force reinstall Zoom?" "N"; then
                brew install --cask --force "zoom" && log_success "Zoom reinstalled" || log_failed "Zoom reinstallation"
            else
                log_skipped "Zoom (already installed)"
            fi
        else
            if confirm "Would you like to install Zoom?" "Y"; then
                brew install --cask "zoom" && log_success "Zoom installed" || log_failed "Zoom installation"
            else
                log_skipped "Zoom"
            fi
        fi

        # SF Symbols Check (SF Symbols.app or SF Symbols Beta.app)
        if [ -d "/Applications/SF Symbols.app" ] || [ -d "/Applications/SF Symbols Beta.app" ] || [ -d "$HOME/Applications/SF Symbols.app" ]; then
            echo -e "${BOLD_GREEN}✓ SF Symbols is already installed.${NC}"
            if confirm "Would you like to force reinstall SF Symbols?" "N"; then
                brew install --cask --force "sf-symbols" && log_success "SF Symbols reinstalled" || log_failed "SF Symbols reinstallation"
            else
                log_skipped "SF Symbols (already installed)"
            fi
        else
            if confirm "Would you like to install SF Symbols?" "Y"; then
                brew install --cask "sf-symbols" && log_success "SF Symbols installed" || log_failed "SF Symbols installation"
            else
                log_skipped "SF Symbols"
            fi
        fi

        # Raycast special setup and configuration import
        if [ -d "/Applications/Raycast.app" ] || [ -d "$HOME/Applications/Raycast.app" ]; then
            echo -e "${BOLD_GREEN}✓ Raycast is already installed.${NC}"
            if [ ! -f ~/.config/raycast/.config_imported ]; then
                if confirm "Would you like to import the saved Raycast configuration?" "Y"; then
                    if [ -f ~/dotfiles/raycast/settings.rayconfig ]; then
                        open ~/dotfiles/raycast/settings.rayconfig
                        mkdir -p ~/.config/raycast
                        touch ~/.config/raycast/.config_imported
                        echo -e "${BOLD_YELLOW}🔔 Opened Raycast settings. Please enter your passphrase in the Raycast UI.${NC}"
                        read -r -p "Press [ENTER] once you have completed the import in Raycast..."
                        log_success "Raycast configuration import triggered"
                    else
                        echo -e "${BOLD_RED}⚠ Raycast config settings.rayconfig not found.${NC}"
                        log_failed "Raycast configuration import (missing file)"
                    fi
                else
                    log_skipped "Raycast configuration import"
                fi
            else
                echo -e "${BOLD_GREEN}✓ Raycast configuration already imported.${NC}"
                log_skipped "Raycast configuration import (already done)"
            fi
        else
            if confirm "Would you like to install Raycast?" "Y"; then
                brew install --cask "raycast"
                if [ -f ~/dotfiles/raycast/settings.rayconfig ]; then
                    open ~/dotfiles/raycast/settings.rayconfig
                    mkdir -p ~/.config/raycast
                    touch ~/.config/raycast/.config_imported
                    echo -e "${BOLD_YELLOW}🔔 Opened Raycast settings. Please enter your passphrase in the Raycast UI.${NC}"
                    read -r -p "Press [ENTER] once you have completed the import in Raycast..."
                    log_success "Raycast installed and configuration import triggered"
                else
                    log_success "Raycast installed (no config file to import)"
                fi
            else
                log_skipped "Raycast"
            fi
        fi
    else
        log_skipped "GUI Applications installation"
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

    # Trigger automated Tmux plugin installation in the background
    if [ -f ~/.tmux/plugins/tpm/bin/install_plugins ]; then
        echo -e "${BOLD_BLUE}🔌 Auto-installing configured Tmux plugins...${NC}"
        if ~/.tmux/plugins/tpm/bin/install_plugins &>/dev/null; then
            log_success "Tmux plugins auto-installed successfully"
        else
            log_failed "Tmux plugins auto-installation"
        fi
    fi
else
    log_skipped "Tmux Plugin Manager setup"
fi

# --- 10. Link Configurations (Stow & Conflict Handling) ---
echo -e "${BOLD_BLUE}🔗 Linking configurations...${NC}"
echo -e "This step uses GNU Stow to symlink configurations from ~/dotfiles to your home directory."
echo -e "It will safely check for conflicts before linking your Zsh profile, Tmux config, and others."
if confirm "Would you like to symlink configurations now?" "Y"; then
    mkdir -p ~/.config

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
                        timestamp=$(date +"%Y%m%d_%H%M%S")
                        echo "Backing up $full_conflict_path to $full_conflict_path.bak.$timestamp"
                        mv "$full_conflict_path" "$full_conflict_path.bak.$timestamp"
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
                    local timestamp
                    timestamp=$(date +"%Y%m%d_%H%M%S")
                    echo "Backing up $dest to $dest.bak.$timestamp..."
                    mv "$dest" "$dest.bak.$timestamp"
                    ln -s "$src" "$dest"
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
        log_skipped ".zshenv (already exists)"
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
echo -e "This will install CLI tools for AI developer assistants:"
echo -e "  - agy (Antigravity CLI)"
echo -e "  - opencode (OpenCode CLI)"
if confirm "Would you like to verify/install developer assistant CLIs (Antigravity & OpenCode)?" "Y"; then
    if [ ! -f ~/.local/bin/agy ]; then
        echo -e "${BOLD_BLUE}Downloading Antigravity CLI...${NC}"
        if curl -fsSL https://antigravity.google/cli/install.sh | bash; then
            log_success "Antigravity CLI installed"
        else
            log_failed "Antigravity CLI installation"
        fi
    else
        echo -e "${BOLD_GREEN}✓ Antigravity CLI already installed.${NC}"
        log_skipped "Antigravity CLI"
    fi

    if [ ! -f ~/.opencode/bin/opencode ]; then
        echo -e "${BOLD_BLUE}Downloading OpenCode CLI...${NC}"
        if curl -fsSL https://opencode.ai/install | bash; then
            log_success "OpenCode CLI installed"
        else
            log_failed "OpenCode CLI installation"
        fi
    else
        echo -e "${BOLD_GREEN}✓ OpenCode CLI already installed.${NC}"
        log_skipped "OpenCode CLI"
    fi
else
    log_skipped "Developer assistant CLIs setup"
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
