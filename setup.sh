if command -v cinnamon-session >/dev/null 2>&1; then
    dconf load /org/cinnamon/desktop/keybindings/ < "$HOME/dotfiles/cinnamon-keybindings.conf"
fi

if command -v nemo >/dev/null 2>&1; then
	gsettings set org.nemo.preferences default-folder-viewer 'list-view' #list view is best
gsettings set org.cinnamon.desktop.keybindings.media-keys terminal '[]' # xbindkeys needs this shortcut free
fi


install_pkgs() {
  if command -v apt-get >/dev/null; then
    sudo apt-get update && sudo apt-get install -y "$@"
  elif command -v pacman >/dev/null; then
    sudo pacman -S --needed --noconfirm "$@"
  else
    echo "unsupported package manager" >&2; return 1
  fi
}

install_pkgs ghostscript vim kitty stow git
