#!/usr/bin/env bash
# curl -fsSL https://raw.githubusercontent.com/xarxaxdev/dotfiles/main/setup.sh | bash
set -euo pipefail

install_pkgs() {
  if command -v apt-get >/dev/null; then
    sudo apt-get update && sudo apt-get install -y "$@"
  elif command -v pacman >/dev/null; then
    sudo pacman -S --needed --noconfirm "$@"
  else
    echo "unsupported package manager" >&2; return 1
  fi
}

desktop_settings() {
  local dir=$1
  if command -v cinnamon-session >/dev/null 2>&1; then
    dconf load /org/cinnamon/desktop/keybindings/ < "$dir/cinnamon-keybindings.conf" \
      || echo "warning: dconf load failed (no desktop session?)" >&2
  fi
  if command -v nemo >/dev/null 2>&1; then
    gsettings set org.nemo.preferences default-folder-viewer 'list-view' || true   # list view is best
    gsettings set org.cinnamon.desktop.keybindings.media-keys terminal '[]' || true # xbindkeys needs this shortcut free
  fi
}

main() {
  local repo=https://github.com/xarxaxdev/dotfiles dir=$HOME/dotfiles

  install_pkgs git stow curl ghostscript vim kitty

  [[ -d $dir/.git ]] || git clone "$repo" "$dir"
  cd "$dir"

  # install_ripgrep, install_fzf, ... go here, before stowing

  for f in .bashrc .bash_profile .profile .bash_logout; do
      [[ -e ~/$f && ! -L ~/$f ]] && mv ~/"$f" ~/"$f.bak"
  done
  stow --no-folding -t "$HOME" */

  desktop_settings "$dir"
}
main "$@"
