# Personal Dotfiles & Development Environment Setup

This repository contains my personal configurations, aliases, development toolchains, and helper scripts managed with GNU Stow.

---

## 🚀 Setup on a New Scratch Machine (Step-by-Step)

Follow these exact steps to replicate this entire environment on a clean macOS installation:

### Step 1: Install macOS Command Line Tools
Open your terminal and run:
```bash
xcode-select --install
```
*Note: A dialog box will appear. Click "Install" and wait for the download to complete.*

### Step 2: Install Homebrew
Install the macOS package manager:
```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

### Step 3: Add Homebrew to your Environment PATH
Run these commands to configure Homebrew in your Zprofile:
```bash
echo 'eval "$(/opt/homebrew/bin/brew shellenv zsh)"' >> ~/.zprofile
eval "$(/opt/homebrew/bin/brew shellenv zsh)"
```

<!-- Before cloning via SSH, set up your GitHub SSH keys:
     https://docs.github.com/en/authentication/connecting-to-github-with-ssh/generating-a-new-ssh-key-and-adding-it-to-the-ssh-agent -->
### Step 4: Clone this Repository
Clone your dotfiles to your home directory. If you haven't set up SSH keys on the new computer yet, use the HTTPS link:

**Using HTTPS (Easiest for fresh setups):**
```bash
git clone https://github.com/dportelafebo/dotfiles.git ~/dotfiles
cd ~/dotfiles
```

**Using SSH (If SSH keys are already configured):**
```bash
git clone git@github.com:dportelafebo/dotfiles.git ~/dotfiles
cd ~/dotfiles
```

### Step 5: Run the Automated Setup Script
This script installs all Homebrew packages/apps, sets up Zsh and Tmux plugin managers, links your config files, and configures runtime environments:
```bash
chmod +x setup.sh
./setup.sh
```

### Step 6: Reload your Terminal
Apply all changes to your current shell:
```bash
source ~/.zshrc
```

---

## 📦 What's Installed Automatically?
* **Development Runtimes:** FNM (Node.js LTS), UV (Python 3.12), Go, FVM (Flutter Version Manager)
* **Shell Setup:** Zsh, Starship prompt, Atuin shell history, zsh-autosuggestions, zsh-syntax-highlighting
* **Terminal multiplexers:** Tmux (with TPM), Zellij
* **Editors:** NeoVim (LazyVim setup)
* **Applications:** Ghostty, Raycast, Obsidian, Slack, Spotify, Zoom, Notion, Superhuman, Cursor, Linear, Codex, Notion Calendar, Docker Desktop
* **CLI Utilities:** bat, eza, fd, fzf, ripgrep, zoxide, direnv, spotify_player, stow
* **Coding Agents:** Claude Code, OpenCode, Antigravity, Cursor Agent CLI
* **Fonts:** JetBrains Mono Nerd Font, SF Symbols
