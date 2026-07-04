#!/usr/bin/env bash

# Exit immediately if a command exits with a non-zero status
set -e

# Change directory to the repository root where this script is located
cd "$(dirname "$0")"

echo "🚀 Starting setup on new machine..."

# 1. Install Homebrew if not installed
if ! command -v brew &> /dev/null; then
    echo "🍺 Installing Homebrew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    eval "$(/opt/homebrew/bin/brew shellenv)"
fi

# Ensure brew is in current shell path
eval "$(/opt/homebrew/bin/brew shellenv)"

# 2. Run Brewfile bundle
echo "📦 Installing Homebrew formulae and casks from Brewfile..."
brew bundle install --file="./Brewfile"

# 3. Create Zsh configuration directories and install plugins
echo "🐚 Installing Zsh plugins..."
mkdir -p ~/.zsh
if [ ! -d ~/.zsh/zsh-autosuggestions ]; then
    git clone https://github.com/zsh-users/zsh-autosuggestions ~/.zsh/zsh-autosuggestions
else
    echo "✓ zsh-autosuggestions already installed."
fi

if [ ! -d ~/.zsh/zsh-syntax-highlighting ]; then
    git clone https://github.com/zsh-users/zsh-syntax-highlighting.git ~/.zsh/zsh-syntax-highlighting
else
    echo "✓ zsh-syntax-highlighting already installed."
fi

# 4. Install Tmux Plugin Manager (TPM)
echo "🔌 Installing Tmux Plugin Manager (TPM)..."
mkdir -p ~/.tmux/plugins
if [ ! -d ~/.tmux/plugins/tpm ]; then
    git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
else
    echo "✓ Tmux Plugin Manager already installed."
fi

# 5. Link configurations using GNU Stow
echo "🔗 Symlinking configurations using Stow..."
mkdir -p ~/.config

# Stow the configurations to ~/.config
stow .

# Symlink Zsh and Tmux configs to home directory
echo "🔗 Symlinking Zsh and Tmux configs to home directory..."
ln -sf ~/dotfiles/zshrc/.zshrc ~/.zshrc
ln -sf ~/dotfiles/tmux/tmux.conf ~/.tmux.conf

# Create .zshenv for uv path if it doesn't exist
if [ ! -f ~/.zshenv ]; then
    echo 'export PATH="$HOME/.local/bin:$PATH"' > ~/.zshenv
fi

# 6. Initialize Runtime environments
echo "⚙️ Initializing development runtime environments..."

# FNM (Node.js)
if command -v fnm &> /dev/null; then
    eval "$(fnm env --use-on-cd)"
    fnm install --lts
    fnm use lts-latest
fi

# UV (Python)
if command -v uv &> /dev/null; then
    uv python install 3.12
fi

# 7. Install Antigravity and OpenCode CLIs
echo "🤖 Installing developer assistant CLIs..."

if [ ! -f ~/.local/bin/agy ]; then
    curl -fsSL https://antigravity.google/cli/install.sh | bash
else
    echo "✓ Antigravity CLI already installed."
fi

if [ ! -f ~/.opencode/bin/opencode ]; then
    curl -fsSL https://opencode.ai/install | bash
else
    echo "✓ OpenCode CLI already installed."
fi

echo "🎉 Setup complete! Restart your terminal or run 'source ~/.zshrc' to apply all changes."
