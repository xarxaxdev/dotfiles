#!/usr/bin/env bash
# curl -fsSL https://raw.githubusercontent.com/xarxaxdev/dotfiles/main/setup.sh | bash
set -euo pipefail

enable_timers() {
  command -v systemctl >/dev/null || return 0
  [[ -f $HOME/.config/systemd/user/pkg_backup.timer ]] || return 0
  systemctl --user daemon-reload \
    && systemctl --user enable --now pkg_backup.timer \
    || echo "warning: could not enable pkg_backup.timer (no user session?)" >&2
}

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

setup_git_profiles() {
  [[ -r /dev/tty ]] || return 0
  local d=$HOME/.config/git name gitdir user email key f
  mkdir -p "$d"
  while read -rp "git profile name (empty to finish): " name < /dev/tty && [[ -n $name ]]; do
    f=$d/config-$name
    [[ -f $f ]] && { echo "config-$name exists, skipping"; continue; }
    read -rp "  directory (e.g. ~/$name/): " gitdir < /dev/tty
    read -rp "  user.name: "  user  < /dev/tty
    read -rp "  user.email: " email < /dev/tty
    read -rp "  ssh key path (empty for none): " key < /dev/tty
    git config --file "$f" user.name  "$user"
    git config --file "$f" user.email "$email"
    [[ -n $key ]] && git config --file "$f" core.sshCommand "ssh -i $key -o IdentitiesOnly=yes"
    git config --file "$d/profiles" "includeIf.gitdir/i:${gitdir%/}/.path" "$f"
  done
}

main() {
  local repo=https://github.com/xarxaxdev/dotfiles dir=$HOME/dotfiles
  if command -v apt-get >/dev/null; then vim_pkg=vim-gtk3 oath_pkg=oathtool
  else vim_pkg=gvim oath_pkg=oath-toolkit; fi
  install_pkgs git git-lfs stow curl ghostscript "$vim_pkg" "$oath_pkg" nodejs  npm kitty

  [[ -d $dir/.git ]] || git clone "$repo" "$dir"
  cd "$dir"

  for f in .bashrc .bash_profile .profile .bash_logout; do
      [[ -e ~/$f && ! -L ~/$f ]] && mv ~/"$f" ~/"$f.bak"
  done
  stow --no-folding -t "$HOME" */

  enable_timers

  setup_git_profiles

  desktop_settings "$dir"
}
main "$@"
