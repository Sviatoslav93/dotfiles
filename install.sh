#!/usr/bin/env bash

set -eo pipefail

cd "$(dirname "$0")"

detect_os() {
  # shellcheck disable=SC1091
  source /etc/os-release
  case "$ID" in
    ubuntu|debian) echo "ubuntu" ;;
    *)
      case "$ID_LIKE" in
        *ubuntu*|*debian*) echo "ubuntu" ;;
        *)
          echo "Unsupported OS: ID=$ID ID_LIKE=$ID_LIKE" >&2
          exit 1
          ;;
      esac
      ;;
  esac
}

install_bat_symlink_ubuntu() {
  if ! command -v bat >/dev/null 2>&1; then
    mkdir -p "$HOME/.local/bin"
    ln -sf "$(command -v batcat)" "$HOME/.local/bin/bat"
  fi
}

install_starship_ubuntu() {
  if ! command -v starship >/dev/null 2>&1; then
    curl -sS https://starship.rs/install.sh | sh -s -- -y
  fi
}

install_gcc_ubuntu() {
  sudo apt-get install -y build-essential gdb
}

install_lazygit_ubuntu() {
  command -v lazygit >/dev/null 2>&1 && return

  local lazygit_version lazygit_arch tmp_dir
  lazygit_version="$(curl -s "https://api.github.com/repos/jesseduffield/lazygit/releases/latest" \
    | grep -Po '"tag_name": *"v\K[^"]*')"
  if [ -z "$lazygit_version" ]; then
    echo "install_lazygit_ubuntu: failed to resolve latest lazygit version" >&2
    exit 1
  fi
  lazygit_arch="$(uname -m | sed -e 's/aarch64/arm64/')"
  tmp_dir="$(mktemp -d)"

  curl -Lo "$tmp_dir/lazygit.tar.gz" \
    "https://github.com/jesseduffield/lazygit/releases/download/v${lazygit_version}/lazygit_${lazygit_version}_Linux_${lazygit_arch}.tar.gz"
  tar xf "$tmp_dir/lazygit.tar.gz" -C "$tmp_dir" lazygit
  sudo install "$tmp_dir/lazygit" -D -t /usr/local/bin/
  rm -rf "$tmp_dir"
}

install_zellij_ubuntu() {
  command -v zellij >/dev/null 2>&1 && return

  local tmp_dir
  tmp_dir="$(mktemp -d)"
  curl -fLo "$tmp_dir/zellij.tar.gz" \
    "https://github.com/zellij-org/zellij/releases/latest/download/zellij-$(uname -m)-unknown-linux-musl.tar.gz"
  tar xf "$tmp_dir/zellij.tar.gz" -C "$tmp_dir" zellij
  sudo install "$tmp_dir/zellij" -D -t /usr/local/bin/
  rm -rf "$tmp_dir"
}

install_yazi_ubuntu() {
  command -v yazi >/dev/null 2>&1 && return
  sudo snap install yazi --classic
}

# Flathub isn't enabled on stock Ubuntu; LocalSend is AirDrop-style file
# sharing with phones/other PCs.
setup_flatpak() {
  flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  flatpak install --user -y --noninteractive flathub org.localsend.localsend_app
}

# Syncthing runs as a user service; web UI at http://127.0.0.1:8384
setup_syncthing() {
  systemctl --user enable --now syncthing.service
}

# Compressed swap in RAM (zram, zstd ~3x): far faster than the disk swap file
# under memory pressure (browsers + IDEs + several agents). zram-tools is in
# apt-packages.txt; /swap.img stays as a lower-priority fallback. High
# swappiness is the usual pairing for zram since swapping to it is cheap.
setup_zram() {
  printf 'ALGO=zstd\nPERCENT=50\nPRIORITY=100\n' | sudo tee /etc/default/zramswap >/dev/null
  echo 'vm.swappiness=150' | sudo tee /etc/sysctl.d/99-zram.conf >/dev/null
  sudo sysctl -q --system
  sudo systemctl enable zramswap.service
  sudo systemctl restart zramswap.service
}

install_wezterm_ubuntu() {
  command -v wezterm >/dev/null 2>&1 && return

  curl -fsSL https://apt.fury.io/wez/gpg.key | sudo gpg --yes --dearmor -o /usr/share/keyrings/wezterm-fury.gpg
  echo 'deb [signed-by=/usr/share/keyrings/wezterm-fury.gpg] https://apt.fury.io/wez/ * *' | sudo tee /etc/apt/sources.list.d/wezterm.list
  sudo apt update
  sudo apt install -y wezterm
}

install_dotnet_ubuntu() {
  sudo apt install -y dotnet-sdk-8.0
}

install_packages_ubuntu() {
  sudo apt update
  sudo apt install -y $(cat apt-packages.txt)

  install_bat_symlink_ubuntu
  install_starship_ubuntu
  install_lazygit_ubuntu
  install_zellij_ubuntu
  install_yazi_ubuntu
  install_wezterm_ubuntu
  install_dotnet_ubuntu
  setup_flatpak
  setup_syncthing
  setup_zram
  tldr --update
}

install_antidote() {
  local ANTIDOTE_DIR="$HOME/.local/share/antidote"
  if [ ! -d "$ANTIDOTE_DIR" ]; then
    git clone --depth=1 https://github.com/mattmc3/antidote.git "$ANTIDOTE_DIR"
  fi
}

install_nerd_font() {
  local FONT_DIR="$HOME/.local/share/fonts/JetBrainsMono"
  if [ ! -d "$FONT_DIR" ]; then
    mkdir -p "$FONT_DIR"
    curl -fLo /tmp/JetBrainsMono.zip \
      https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip
    unzip -o /tmp/JetBrainsMono.zip -d "$FONT_DIR"
    rm /tmp/JetBrainsMono.zip
    fc-cache -f "$FONT_DIR"
  fi
}

install_nodejs() {
  # PROFILE=/dev/null: don't let the nvm installer append to ~/.zshrc/~/.bashrc;
  # zsh/.zshenv + nvm.zsh already handle PATH and lazy-loading.
  if [ ! -s "$HOME/.nvm/nvm.sh" ]; then
    curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.5/install.sh | PROFILE=/dev/null bash
  fi

  # in lieu of restarting the shell
  \. "$HOME/.nvm/nvm.sh"

  # No-op when Node 24 is already installed
  nvm install 24
  corepack enable pnpm
}

# Claude Code (native installer → ~/.local/bin/claude; self-updates)
install_claude_code() {
  command -v claude >/dev/null 2>&1 && return
  curl -fsSL https://claude.ai/install.sh | bash
}

# uv (→ ~/.local/bin): Python toolchain; many MCP servers run via `uvx`
install_uv() {
  command -v uv >/dev/null 2>&1 && return
  curl -LsSf https://astral.sh/uv/install.sh | env UV_NO_MODIFY_PATH=1 sh
}

stow_packages() {
  # --no-folding: stow individual files instead of a whole directory when the
  # target doesn't exist yet. Without it, e.g. `stow claude` on a machine with
  # no ~/.claude would symlink ~/.claude itself into the repo, so every
  # runtime file Claude Code writes under ~/.claude (credentials, sessions,
  # history, cache...) would land inside this git repo.
  stow --no-folding zsh
  stow --no-folding alacritty
  stow --no-folding starship
  stow --no-folding nvim
  stow --no-folding claude
  stow --no-folding lazygit
  stow --no-folding zellij
  stow --no-folding git
}

main() {
  local OS
  OS="$(detect_os)"

  [ "$OS" = "ubuntu" ] && install_packages_ubuntu

  install_antidote
  install_nerd_font
  install_nodejs
  install_claude_code
  install_uv

  stow_packages
}

main "$@"
