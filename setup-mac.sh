#!/usr/bin/env bash
set -euo pipefail

# Re-runnable macOS setup script.
# Usage:
#   bash setup-mac.sh
#   DOTFILES_REPO="https://github.com/pratik-m/dotfiles.git" bash setup-mac.sh --overwrite-dotfiles

# ---- Configuration (override with env vars) ----
DOTFILES_REPO="${DOTFILES_REPO:-https://github.com/pratik-m/dotfiles.git}"
DOTFILES_BRANCH="${DOTFILES_BRANCH:-main}"
DOTFILES_DIR="${DOTFILES_DIR:-$HOME/.dotfiles}"
OVERWRITE_DOTFILES="${OVERWRITE_DOTFILES:-0}"

# Homebrew formulae (CLI packages)
BREW_FORMULAE=(
  git
  stow
  zsh
  tmux
  neovim
  fzf
  ripgrep
  fd
  jq
  wget
  tree
  python
  node
  rust
  docker
  gh
  uv
  bat
  tealdeer
  eza
  zoxide
  starship
  atuin
  lazygit
  btop
  htop
  yq
  ncdu
  mise
)

# Homebrew casks (GUI apps)
BREW_CASKS=(
  iterm2
  visual-studio-code
  rectangle
  firefox
  ghostty
  sublime-text
  zed
  google-chrome
  obsidian
  raycast
)

# AI agent CLIs installed via npm
# format: "<display_name>:<npm_package>"
NPM_GLOBAL_PACKAGES=(
  "codex:@openai/codex"
  "claude:@anthropic-ai/claude-code"
  "opencode:opencode-ai"
  "pi:@mariozechner/pi-coding-agent"
)

log() {
  printf "\n[%s] %s\n" "$(date +"%H:%M:%S")" "$*"
}

usage() {
  cat <<'USAGE'
Usage:
  bash setup-mac.sh [--overwrite-dotfiles]

Flags:
  --overwrite-dotfiles   Clone/pull/stow dotfiles for this run.
USAGE
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --overwrite-dotfiles)
        OVERWRITE_DOTFILES=1
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        echo "Unknown argument: $1" >&2
        usage
        exit 1
        ;;
    esac
    shift
  done
}

require_macos() {
  if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "This script is for macOS only." >&2
    exit 1
  fi
}

ensure_xcode_cli_tools() {
  if xcode-select -p >/dev/null 2>&1; then
    log "Xcode Command Line Tools already installed"
    return
  fi

  log "Installing Xcode Command Line Tools"
  xcode-select --install || true
  echo "Please complete the Xcode Command Line Tools installation UI, then re-run this script."
  exit 1
}

# 1) macOS defaults/overrides
apply_macos_defaults() {
  log "Applying macOS defaults"

  # Faster key repeat
  defaults write NSGlobalDomain KeyRepeat -int 2
  defaults write NSGlobalDomain InitialKeyRepeat -int 15

  # Show hidden files in Finder
  defaults write com.apple.finder AppleShowAllFiles -bool true

  # Show path bar and status bar in Finder
  defaults write com.apple.finder ShowPathbar -bool true
  defaults write com.apple.finder ShowStatusBar -bool true

  # Save screenshots to a dedicated folder
  mkdir -p "$HOME/Screenshots"
  defaults write com.apple.screencapture location -string "$HOME/Screenshots"

  # Avoid creating .DS_Store on network volumes
  defaults write com.apple.desktopservices DSDontWriteNetworkStores -bool true

  # Use AirDrop over every interface
  defaults write com.apple.NetworkBrowser BrowseAllInterfaces 1

  # Restart affected apps/services (ignore errors if not running)
  killall Finder 2>/dev/null || true
  killall SystemUIServer 2>/dev/null || true
}

ensure_homebrew() {
  if command -v brew >/dev/null 2>&1; then
    log "Homebrew already installed"
    return
  fi

  log "Installing Homebrew"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

  # Configure shell path for current process and future shells
  if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
    if ! grep -q '/opt/homebrew/bin/brew shellenv' "$HOME/.zprofile" 2>/dev/null; then
      echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "$HOME/.zprofile"
    fi
  elif [[ -x /usr/local/bin/brew ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
    if ! grep -q '/usr/local/bin/brew shellenv' "$HOME/.zprofile" 2>/dev/null; then
      echo 'eval "$(/usr/local/bin/brew shellenv)"' >> "$HOME/.zprofile"
    fi
  fi
}

# 2) Homebrew install/update
setup_homebrew() {
  ensure_homebrew
  log "Updating Homebrew"
  brew update
}

# 3) packages/tools/utilities via Homebrew
install_brew_packages() {
  log "Installing Homebrew formulae"
  for formula in "${BREW_FORMULAE[@]}"; do
    if brew list "$formula" >/dev/null 2>&1; then
      echo "  - $formula (already installed)"
    else
      echo "  - $formula"
      brew install "$formula"
    fi
  done

  log "Installing Homebrew casks"
  for cask in "${BREW_CASKS[@]}"; do
    if brew list --cask "$cask" >/dev/null 2>&1; then
      echo "  - $cask (already installed)"
    else
      echo "  - $cask"
      brew install --cask "$cask"
    fi
  done

  log "Installing tapped Homebrew tools"
  if brew tap | grep -q '^tobi/try$'; then
    echo "  - tobi/try tap (already added)"
  else
    echo "  - adding tap tobi/try"
    brew tap tobi/try https://github.com/tobi/try
  fi

  if brew list try >/dev/null 2>&1; then
    echo "  - try (already installed)"
  else
    echo "  - try"
    brew install try
  fi

  log "Running brew cleanup"
  brew cleanup
}

install_npm_global_tools() {
  if ! command -v npm >/dev/null 2>&1; then
    log "npm not found; skipping AI CLI installs"
    return
  fi

  log "Installing/updating AI CLIs via npm"
  for entry in "${NPM_GLOBAL_PACKAGES[@]}"; do
    name="${entry%%:*}"
    pkg="${entry#*:}"

    if npm list -g --depth=0 "$pkg" >/dev/null 2>&1; then
      echo "  - $name ($pkg) [updating]"
    else
      echo "  - $name ($pkg) [installing]"
    fi
    npm install -g "${pkg}@latest"
  done
}

# 4) Get/apply config via stow from your GitHub repo
setup_dotfiles_with_stow() {
  if [[ "$OVERWRITE_DOTFILES" != "1" ]]; then
    log "Dotfiles sync/stow skipped (use --overwrite-dotfiles to enable)"
    return
  fi

  log "Setting up dotfiles from: $DOTFILES_REPO (branch: $DOTFILES_BRANCH)"

  if [[ -d "$DOTFILES_DIR/.git" ]]; then
    log "Dotfiles repo exists; pulling latest"
    git -C "$DOTFILES_DIR" fetch origin
    git -C "$DOTFILES_DIR" checkout "$DOTFILES_BRANCH"
    git -C "$DOTFILES_DIR" pull --ff-only origin "$DOTFILES_BRANCH"
  else
    if [[ -e "$DOTFILES_DIR" ]]; then
      echo "DOTFILES_DIR exists but is not a git repo: $DOTFILES_DIR" >&2
      echo "Either remove/rename it, or skip --overwrite-dotfiles." >&2
      exit 1
    fi
    log "Cloning dotfiles repo"
    git clone --branch "$DOTFILES_BRANCH" "$DOTFILES_REPO" "$DOTFILES_DIR"
  fi

  log "Applying stow packages"
  # Applies each top-level directory as a stow package.
  while IFS= read -r pkg; do
    [[ -z "$pkg" ]] && continue
    echo "  - stow $pkg"
    stow -d "$DOTFILES_DIR" -t "$HOME" "$pkg"
  done < <(find "$DOTFILES_DIR" -mindepth 1 -maxdepth 1 -type d -not -name '.git' -exec basename {} \;)
}

main() {
  parse_args "$@"

  require_macos
  ensure_xcode_cli_tools

  apply_macos_defaults
  setup_homebrew
  install_brew_packages
  install_npm_global_tools
  setup_dotfiles_with_stow

  log "Done. Some changes require logout/restart to fully apply."
}

main "$@"
