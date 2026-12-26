#
# ~/.profile: environment for every login path (TTY, SSH, display manager)
# POSIX sh only. No bashisms, because the DM may run this under dash.
#
   


# XDG standard
export XDG_CONFIG_HOME="${HOME}/.config"
export XDG_CACHE_HOME="${HOME}/.cache"
export XDG_DATA_HOME="${HOME}/.local/share"
export XDG_STATE_HOME="${HOME}/.local/state"

export EDITOR="vim"
export BROWSER="chromium"
# clanker setup
export LLM_BACKEND=llama-server
export LLM_GENERAL_MODEL="unsloth/Qwen4-35B-A3B-GGUF:UD-Q4_K_XL"
export LLM_ARGS="-ngl 99 --n-cpu-moe 38 -b 2048 -ub 2048 -np 1 -fa on --no-mmproj --load-mode mmap --lazy-mode on -ot per_layer_token_embd=CPU --reasoning-budget 500"
export LLAMA_ARG_THINK_BUDGET_MESSAGE="Enough thinking, now do the next action."
#export LLM_BACKEND=ollama LLM_GENERAL_MODEL="qwen4:35b-a3b"
export LLM_CONTEXT=65536
export LLM_KV_CACHE=q8_0
export LLM_CODING_MODEL="qwen3.5:9b"
export LLM_BACKEND=llama-server LLM_ARGS="-ngl 99 --n-cpu-moe 99 -b 2048 -ub 2048"

export PASSWORD_STORE_DIR="$XDG_DATA_HOME/pass"
export PASSAGE_DIR="$XDG_DATA_HOME/passage/store"
export PASSAGE_IDENTITIES_FILE="$XDG_DATA_HOME/passage/identities"
export PKG_BACKUP_PATH="$XDG_DATA_HOME/pkg_backup"
export PATH="$HOME/.cargo/bin:$PATH"

# Keyboard layouts for wlroots Wayland compositors (somewm, sway); X11 uses ~/.xprofile
export XKB_DEFAULT_LAYOUT="us,de,es"
export XKB_DEFAULT_VARIANT=",,cat"
export XKB_DEFAULT_OPTIONS="grp:alt_space_toggle,caps:escape"

export XCURSOR_THEME=Adwaita XCURSOR_SIZE=24
export QTWEBENGINE_CHROMIUM_FLAGS="--blink-settings=preferredColorScheme=0"


export CRYPTOGRAPHY_OPENSSL_NO_LEGACY=1 #This makes conda environments in python not whiny
# prepend to PATH unless already present; the last call ends up first
path_prepend() {
  case ":$PATH:" in *":$1:"*) ;; *) PATH="$1:$PATH" ;; esac
}
[ -d /opt/BSManager ] && path_prepend /opt/BSManager
[ -d "$HOME/google-cloud-sdk/bin" ] && path_prepend "$HOME/google-cloud-sdk/bin"
path_prepend "$HOME/.local/bin"
export PATH
unset -f path_prepend
