#!/usr/bin/env bash
set -eo pipefail
cd "$(dirname "$0")"

if ! command -v dconf >/dev/null 2>&1; then
  echo "apply.sh: dconf CLI not found (sudo apt install dconf-cli)" >&2
  exit 1
fi

if [ ! -f settings.ini ]; then
  echo "apply.sh: gnome/settings.ini not found" >&2
  exit 1
fi

echo "This merges gnome/settings.ini into your live dconf database (dconf load /)."
echo "Every key in the file overwrites your current value; keys not in the file are left as they are."
read -r -p "Continue? [y/N] " reply
case "$reply" in
  y|Y) ;;
  *) echo "Aborted."; exit 1 ;;
esac

# Back up the live database first (outside the repo: it's machine-specific and
# the repo is public). Restoring it puts back every value the load changed, but
# doesn't remove keys the load added that weren't set before.
backup_dir="${XDG_STATE_HOME:-$HOME/.local/state}/dconf-backups"
mkdir -p "$backup_dir"
backup="$backup_dir/dconf-$(date +%Y%m%d-%H%M%S).ini"
dconf dump / > "$backup"
echo "Backed up current settings to $backup"

dconf load / < settings.ini
echo "Applied gnome/settings.ini to the live dconf database."
echo "To undo: dconf load / < \"$backup\""
