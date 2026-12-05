#
# ~/.profile 
#
# Runs at each login


# XDG standard
export XDG_CONFIG_HOME="${HOME}/.config"
export XDG_CACHE_HOME="${HOME}/.cache"
export XDG_DATA_HOME="${HOME}/.local/share"
export XDG_STATE_HOME="${HOME}/.local/state"

export EDITOR="vim"
export PASSWORD_STORE_DIR="$XDG_DATA_HOME/pass"
export PKG_BACKUP_PATH="$XDG_DATA_HOME/pkg_backup"

export CRYPTOGRAPHY_OPENSSL_NO_LEGACY=1 #This makes conda environments in python not whiny
export PATH="/opt/BSManager:$PATH"
export PATH="$HOME/.local/bin:$PATH"
[ -d "$HOME/google-cloud-sdk/bin" ] && export PATH="$HOME/google-cloud-sdk/bin:$PATH"


