if command -v cinnamon-session >/dev/null 2>&1; then
    dconf load /org/cinnamon/desktop/keybindings/ < "$HOME/dotfiles/cinnamon-keybindings.conf"
fi

if command -v nemo >/dev/null 2>&1; then
	gsettings set org.nemo.preferences default-folder-viewer 'list-view' #list view is best
gsettings set org.cinnamon.desktop.keybindings.media-keys terminal '[]' # xbindkeys needs this shortcut free
fi
