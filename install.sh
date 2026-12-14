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

# A few GNOME settings applied explicitly with gsettings, so a fresh machine
# gets them without gnome/apply.sh (which loads the whole dconf snapshot and is
# never run from here). Setting a key to its current value is a no-op, so this
# is safe to re-run. Needs a logged-in GNOME session (session D-Bus).
setup_gnome_settings() {
  command -v gsettings >/dev/null 2>&1 || return 0
  if [ -z "$DBUS_SESSION_BUS_ADDRESS" ]; then
    echo "setup_gnome_settings: no session D-Bus, skipping (run from a GNOME session)" >&2
    return 0
  fi

  # Window buttons: minimize, maximize, close on the right
  gsettings set org.gnome.desktop.wm.preferences button-layout ':minimize,maximize,close'
  gsettings set org.gnome.mutter center-new-windows true
  # Fractional scaling (125%/150%...) and sharp XWayland apps when scaled
  gsettings set org.gnome.mutter experimental-features "['scale-monitor-framebuffer', 'xwayland-native-scaling']"
  gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'
  gsettings set org.gnome.desktop.interface enable-hot-corners false
  gsettings set org.gnome.desktop.peripherals.touchpad tap-to-click true
  gsettings set org.gnome.desktop.peripherals.touchpad natural-scroll true

  setup_ulauncher_hotkey
}

# Alt+Space → `ulauncher-toggle` as a GNOME custom shortcut (on Wayland
# Ulauncher can't grab a global hotkey itself). Appended to the existing
# custom shortcuts, never replacing them, and skipped when one already runs
# ulauncher-toggle (e.g. custom0 from gnome/settings.ini). Alt+Space is also
# GNOME's default window-menu shortcut, so that one is cleared.
setup_ulauncher_hotkey() {
  local schema=org.gnome.settings-daemon.plugins.media-keys
  local new_path=/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/ulauncher/
  local list path

  gsettings set org.gnome.desktop.wm.keybindings activate-window-menu "@as []"

  list="$(gsettings get "$schema" custom-keybindings)"
  for path in $(grep -o "'[^']*'" <<<"$list" | tr -d "'" || true); do
    [ "$(gsettings get "$schema.custom-keybinding:$path" command)" = "'ulauncher-toggle'" ] && return
  done

  gsettings set "$schema.custom-keybinding:$new_path" name 'Ulauncher'
  gsettings set "$schema.custom-keybinding:$new_path" command 'ulauncher-toggle'
  gsettings set "$schema.custom-keybinding:$new_path" binding '<Alt>space'
  if [ "$list" = "@as []" ]; then
    gsettings set "$schema" custom-keybindings "['$new_path']"
  else
    gsettings set "$schema" custom-keybindings "${list%]}, '$new_path']"
  fi
}

# Ulauncher app launcher (not in the Ubuntu archive): latest stable .deb from
# GitHub releases, not the upstream PPA, because Launchpad isn't reachable from
# every network (and a dead PPA breaks every later `apt update`). `apt-get
# install ./file.deb` pulls its dependencies from the archive. Alt+Space →
# `ulauncher-toggle` is set up in setup_gnome_settings; the shipped systemd
# user service keeps it running in the background.
install_ulauncher_ubuntu() {
  if ! command -v ulauncher >/dev/null 2>&1; then
    local deb_url tmp_dir
    deb_url="$(curl -fsSL https://api.github.com/repos/Ulauncher/Ulauncher/releases/latest \
      | grep -Po '"browser_download_url": *"\K[^"]*_all\.deb')"
    if [ -z "$deb_url" ]; then
      echo "install_ulauncher_ubuntu: failed to resolve latest Ulauncher .deb" >&2
      exit 1
    fi
    tmp_dir="$(mktemp -d)"
    chmod 755 "$tmp_dir" # readable by apt's _apt user (avoids "unsandboxed" notice)
    curl -fLo "$tmp_dir/ulauncher.deb" "$deb_url"
    sudo apt-get install -y "$tmp_dir/ulauncher.deb"
    rm -rf "$tmp_dir"
  fi
  systemctl --user enable --now ulauncher.service
}

# GitHub Dark/Light Default for Ulauncher, following GNOME's light/dark mode
# (the `ulauncher` stow package; see ~/.local/bin/ulauncher-theme-sync). Runs
# after stow_packages, since the service and script come from the package.
# Selects the generated github-default theme only while the stock default
# ("light") is still set, so a theme picked in Ulauncher's preferences stays.
setup_ulauncher_theme() {
  command -v ulauncher >/dev/null 2>&1 || return 0
  if [ -z "$DBUS_SESSION_BUS_ADDRESS" ]; then
    echo "setup_ulauncher_theme: no session D-Bus, skipping (run from a GNOME session)" >&2
    return 0
  fi

  systemctl --user daemon-reload
  systemctl --user enable --now ulauncher-theme-sync.service

  local settings="$HOME/.config/ulauncher/settings.json" current=light
  [ -f "$settings" ] && current="$(jq -r '."theme-name" // "light"' "$settings")"
  [ "$current" = light ] || return 0
  if [ -f "$settings" ]; then
    jq '."theme-name" = "github-default"' "$settings" >"$settings.tmp"
    mv -f "$settings.tmp" "$settings"
  else
    mkdir -p "$(dirname "$settings")"
    echo '{"theme-name": "github-default"}' >"$settings"
  fi
  # theme-name is only read at startup
  systemctl --user try-restart ulauncher.service
}

# Docker Engine + Compose/Buildx plugins from Docker's official apt repo
# (https://docs.docker.com/engine/install/ubuntu/). Guarded on docker-ce, not
# `command -v docker`, so an Ubuntu-archive docker.io gets replaced. Adds $USER
# to the docker group (root-equivalent); log out/in for it to take effect.
install_docker_ubuntu() {
  # dpkg -s alone also succeeds for removed packages with leftover config files
  is_installed() { dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q '^install ok installed$'; }
  is_installed docker-ce && return

  # Remove conflicting packages, but only those actually installed
  local pkg conflicting=()
  for pkg in docker.io docker-doc docker-compose docker-compose-v2 podman-docker containerd runc; do
    is_installed "$pkg" && conflicting+=("$pkg")
  done
  [ "${#conflicting[@]}" -gt 0 ] && sudo apt-get remove -y "${conflicting[@]}"

  sudo install -m 0755 -d /etc/apt/keyrings
  sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  sudo chmod a+r /etc/apt/keyrings/docker.asc

  local codename
  # shellcheck disable=SC1091
  codename="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")"
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${codename} stable" \
    | sudo tee /etc/apt/sources.list.d/docker.list >/dev/null

  sudo apt-get update
  sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

  sudo systemctl enable --now docker.service containerd.service
  sudo usermod -aG docker "$USER"
}

# Latest .NET 10 and 11 SDKs side by side in ~/.dotnet via Microsoft's
# dotnet-install.sh (Ubuntu's archive ships one SDK per release and lags).
# Idempotent: the script skips versions already installed, and re-running it
# picks up newer patch releases. PATH/DOTNET_ROOT are set in zsh/.zshenv.
install_dotnet_ubuntu() {
  local script channel
  script="$(mktemp)"
  curl -fsSL https://dot.net/v1/dotnet-install.sh -o "$script"
  for channel in 10.0 11.0; do
    bash "$script" --channel "$channel" --install-dir "$HOME/.dotnet" --no-path
  done
  rm -f "$script"
}

install_packages_ubuntu() {
  sudo apt update
  sudo apt install -y $(cat apt-packages.txt)

  install_gcc_ubuntu
  install_bat_symlink_ubuntu
  install_starship_ubuntu
  install_lazygit_ubuntu
  install_zellij_ubuntu
  install_yazi_ubuntu
  install_ulauncher_ubuntu
  install_docker_ubuntu
  install_dotnet_ubuntu
  setup_flatpak
  setup_syncthing
  setup_zram
  setup_gnome_settings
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
  stow --no-folding ghostty
  stow --no-folding starship
  stow --no-folding nvim
  stow --no-folding claude
  stow --no-folding lazygit
  stow --no-folding zellij
  stow --no-folding ulauncher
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

  if [ "$OS" = "ubuntu" ]; then setup_ulauncher_theme; fi
}

main "$@"
