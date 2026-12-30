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

install_yay() {
  command -v pacman >/dev/null || return 0   # Arch only
  command -v yay >/dev/null && return 0
  local tmp; tmp=$(mktemp -d)
  sudo pacman -S --needed --noconfirm base-devel git \
    && git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin" \
    && (cd "$tmp/yay-bin" && makepkg -si --noconfirm) \
    || echo "warning: could not install yay" >&2
  rm -rf "$tmp"
}

install_tailscale() {
  command -v tailscale >/dev/null || curl -fsSL https://tailscale.com/install.sh | sh
  command -v systemctl >/dev/null \
    && sudo systemctl enable --now tailscaled \
    || echo "warning: could not enable tailscaled" >&2
  sudo tailscale set --operator="$USER" \
    || echo "warning: could not set tailscale operator (daemon not up yet?)" >&2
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
  local d=$HOME/.config/git name gitdir user email key f tmp
  mkdir -p "$d"
  echo "ONLY IMPORTANT IF USING MULTIPLE PROFILES UNDER GIT (work under a certain subfolder,etc)"
  echo "Git profiles: a profile sets name, email and ssh key for repos under a directory."
  echo "Leave the directory empty to make it the default for ALL repos (specific directories override it)."
  while read -rp "profile name, e.g. work, personal (empty to finish): " name < /dev/tty && [[ -n $name ]]; do
    f=$d/config-$name
    [[ -f $f ]] && { echo "config-$name exists, skipping"; continue; }
    read -rp "  parent directory for this profile (e.g. ~/$name/), empty = default for all repos: " gitdir < /dev/tty
    read -rp "  commit author name (user.name): " user < /dev/tty
    read -rp "  commit email (user.email): " email < /dev/tty
    read -rp "  ssh private key path, e.g. ~/.ssh/git_$name (empty = ~/.ssh/git_$name): " key < /dev/tty
    git config --file "$f" user.name  "$user"
    git config --file "$f" user.email "$email"
    key=${key:-"~/.ssh/git_$name"}
    git config --file "$f" core.sshCommand "ssh -i $key -o IdentitiesOnly=yes"
    if [[ -z $gitdir ]]; then
      # default profile: replace any previous one and put it FIRST so specific profiles override it
      git config --file "$d/profiles" --unset-all include.path 2>/dev/null || true
      tmp=$(mktemp)
      git config --file "$tmp" include.path "$f"
      [[ -f $d/profiles ]] && cat "$d/profiles" >> "$tmp"
      mv "$tmp" "$d/profiles"
    else
      git config --file "$d/profiles" "includeIf.gitdir/i:${gitdir%/}/.path" "$f"
    fi
  done
}

build_coc() {
  local src=$1/vim/.config/vim/pack/plugins/start/coc.nvim
  local dst=$HOME/.config/vim/pack/plugins/start/coc.nvim
  [[ -d $src && ! -f $dst/build/index.js ]] || return 0
  (cd "$src" && npm ci) && [[ -f $src/build/index.js ]] \
    && ln -sfn "$src/build" "$dst/build" \
    || echo "warning: coc.nvim build failed" >&2
}



# PineTab2 only: landscape panel (kernel, X11, touch), no suspend on keyboard fold, saner wifi
setup_pinetab2() {
  [[ -r /proc/device-tree/model ]] && tr -d '\0' < /proc/device-tree/model | grep -q PineTab2 || return 0
  local arg='video=DSI-1:panel_orientation=right_side_up' bt=/boot/boot.txt

  # 1. panel orientation on the kernel cmdline (boot.txt is a pacman backup file, survives updates)
  if [[ -f $bt ]] && ! grep -q "$arg" "$bt"; then
    sudo cp "$bt" "$bt.bak"
    sudo sed -E -i "0,/^setenv bootargs/ s/^(setenv bootargs.*[^\"])(\"?)\$/\1 $arg\2/" "$bt"
    (cd /boot && sudo ./mkscr) || echo "warning: mkscr failed, boot.scr not rebuilt" >&2
  fi

  # 2. logind: keyboard fold trips the lid sensor (ignore it); power key suspends, long press powers off
  sudo mkdir -p /etc/systemd/logind.conf.d
  sudo rm -f /etc/systemd/logind.conf.d/lid.conf
  printf '[Login]\nHandleLidSwitch=ignore\nHandleLidSwitchExternalPower=ignore\nHandlePowerKey=suspend\nHandlePowerKeyLongPress=poweroff\n' \
    | sudo tee /etc/systemd/logind.conf.d/pinetab.conf >/dev/null

  # 3. bes2600 wifi behaves better without power saving
  sudo mkdir -p /etc/NetworkManager/conf.d
  printf '[connection]\nwifi.powersave = 2\n' \
    | sudo tee /etc/NetworkManager/conf.d/wifi-powersave.conf >/dev/null

  # 4. touchscreen follows the landscape rotation, done in libinput so it works in every session
  #    (somewm doesn't rotate touch input itself)
  printf '%s\n' 'ACTION=="add|change", KERNEL=="event*", ATTRS{name}=="Goodix Capacitive TouchScreen", ENV{LIBINPUT_CALIBRATION_MATRIX}="0 1 0 -1 0 1"' \
    | sudo tee /etc/udev/rules.d/99-pinetab-touch.rules >/dev/null
  # Plasma rotates touch itself; undo the udev matrix there (identity), or it rotates twice
  if command -v kwriteconfig6 >/dev/null; then
    kwriteconfig6 --file kcminputrc --group Libinput --group 1046 --group 911 \
      --group "Goodix Capacitive TouchScreen" --key CalibrationMatrix "1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1"
  fi

  # 5. X11 sessions (SDDM greeter, awesome) rotate the panel via Xorg; Wayland via rc.lua/kanshi
  sudo mkdir -p /etc/X11/xorg.conf.d
  printf 'Section "Monitor"\n    Identifier "DSI-1"\n    Option "Rotate" "right"\nEndSection\n' \
    | sudo tee /etc/X11/xorg.conf.d/20-pinetab-rotate.conf >/dev/null
}


# Acer Nitro ANV16-41 only
setup_nitro() {
  grep -qx 'Nitro ANV16-41' /sys/class/dmi/id/product_name 2>/dev/null || return 0
  # amdgpu sometimes picks AUX backlight, which the panel ignores; force PWM
  local f=/etc/default/grub arg='amdgpu.backlight=0'
  if [[ -f $f ]] && ! grep -q "$arg" "$f"; then
    sudo cp "$f" "$f.bak"
    sudo sed -E -i "s/^(GRUB_CMDLINE_LINUX_DEFAULT=\"[^\"]*)\"/\1 $arg\"/" "$f"
    sudo grub-mkconfig -o /boot/grub/grub.cfg
  fi
  # local LLMs and the sandbox VM
  sudo pacman -S --needed --noconfirm ollama-cuda llama-cpp ggml-cuda nftables socat containerd nerdctl cni-plugins
  yay -S --needed --noconfirm kata-all-bin voxtype-bin
  sudo ln -sf /opt/kata/runtime-rs/bin/containerd-shim-kata-v2 /usr/local/bin/
  voxtype setup --download --model small
}

# KDE Plasma: same cross-desktop shortcuts as awesome (custom command shortcuts)
setup_kde_shortcuts() {
  command -v kwriteconfig6 >/dev/null || return 0
  local apps=$HOME/.local/share/applications name key cmd
  mkdir -p "$apps"
  # free Ctrl+Alt+T from Konsole and Ctrl+Esc from System Monitor
  kwriteconfig6 --file kglobalshortcutsrc --group services --group org.kde.konsole.desktop --key _launch none
  kwriteconfig6 --file kglobalshortcutsrc --group services --group org.kde.plasma-systemmonitor.desktop --key _launch none
  while IFS='|' read -r name key cmd; do
    printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\nNoDisplay=true\nX-KDE-GlobalAccel-CommandShortcut=true\n' \
      "$name" "$cmd" > "$apps/net.local.$name.desktop"
    kwriteconfig6 --file kglobalshortcutsrc --group services --group "net.local.$name.desktop" --key _launch "$key"
  done <<'EOF'
kitty|Ctrl+Alt+T|kitty --start-as=maximized
passagemenu|Ctrl+Alt+P|passagemenu-otp -i
nmdmenu|Ctrl+Alt+N|networkmanager_dmenu -i
emoji|Ctrl+Alt+J|dmenu-emoji
omnifind|Ctrl+Alt+F|omnifind
screencap|Print|screencap
j4|Ctrl+Esc|sh -c 'j4-dmenu-desktop --dmenu=bemenu --display-binary --usage-log=${XDG_CACHE_HOME:-$HOME/.cache}/j4-dmenu-desktop-usage.log'
EOF

  # Super alone -> j4 (instead of the start menu)
  kwriteconfig6 --file kwinrc --group ModifierOnlyShortcuts --key Meta \
    "org.kde.kglobalaccel,/component/net_local_j4_desktop,org.kde.kglobalaccel.Component,invokeShortcut,_launch"

  # KWin actions: same desktop navigation as awesome
  local kw=(--file kglobalshortcutsrc --group kwin)
  kwriteconfig6 "${kw[@]}" --key "Switch One Desktop to the Left"  "Ctrl+Alt+Left,Meta+Ctrl+Left,Switch One Desktop to the Left"
  kwriteconfig6 "${kw[@]}" --key "Switch One Desktop to the Right" "Ctrl+Alt+Right,Meta+Ctrl+Right,Switch One Desktop to the Right"
  kwriteconfig6 "${kw[@]}" --key "Window One Desktop to the Left"  "Ctrl+Shift+Alt+Left,Meta+Ctrl+Shift+Left,Window One Desktop to the Left"
  kwriteconfig6 "${kw[@]}" --key "Window One Desktop to the Right" "Ctrl+Shift+Alt+Right,Meta+Ctrl+Shift+Right,Window One Desktop to the Right"
}

install_base_pkgs() {
  local pkgs=(
    git git-lfs stow curl ghostscript nodejs npm kitty rsync nmap file
    awesome picom xcape autorandr j4-dmenu-desktop maim age xdotool xclip brightnessctl ddcutil
    gammastep bemenu wl-clipboard xbindkeys grim slurp wtype kanshi wlr-randr
    visidata podman podman-compose
  )
  if command -v apt-get >/dev/null; then
    pkgs+=(vim oathtool x11-xserver-utils xinput fd-find pulseaudio-utils libnotify-bin zbar-tools )
  else
    pkgs+=(gvim oath-toolkit xorg-xrandr xorg-xinput fd libpulse libnotify zbar bluetui bemenu-x11 bemenu-wayland)
  fi
  install_pkgs "${pkgs[@]}"
}

setup_ddcutil() {
  echo i2c-dev | sudo tee /etc/modules-load.d/i2c-dev.conf >/dev/null
  getent group i2c >/dev/null || return 0
  sudo usermod -aG i2c "$USER"
}

install_aur_pkgs() {
  command -v yay >/dev/null || return 0
  sudo timedatectl set-ntp true
  sudo pacman -S --needed --noconfirm pipewire pipewire-pulse wireplumber
  systemctl --user enable --now pipewire pipewire-pulse wireplumber \
    || echo "warning: could not enable pipewire (no user session?)" >&2
  yay -S --needed --noconfirm --mflags --ignorearch somewm \
    || echo "warning: somewm AUR install failed" >&2
  yay -S --needed --noconfirm yt-dlp-nightly-bin yt-dlp-ejs dmenu-emoji ttf-droid falkon deno-stable-bin \
    || echo "warning: (yt-dlp, dmenu-emoji, ttf-droid) AUR install failed" >&2
  yay -S --needed --noconfirm --mflags --ignorearch networkmanager-dmenu-git \
    || echo "warning: some AUR packages failed" >&2
}

stow_dotfiles() {
  local repo=$1 dir=$2 f
  [[ -d $dir/.git ]] || git clone "$repo" "$dir"
  cd "$dir"
  for f in .bashrc .bash_profile .profile .bash_logout; do
      [[ -e ~/$f && ! -L ~/$f ]] && mv ~/"$f" ~/"$f.bak"
  done
  stow --no-folding --ignore='coc\.nvim/(node_modules|build)' -t "$HOME" */
}

# keyboard layouts + CapsLock -> Escape; US first
setup_keyboard() {
  local layouts='us,de,es' variants=',,cat' options='grp:alt_space_toggle,caps:escape'
  if command -v apt-get >/dev/null; then   # Debian/Ubuntu block localectl; this file covers X11 and TTY
    printf 'XKBMODEL="pc105"\nXKBLAYOUT="%s"\nXKBVARIANT="%s"\nXKBOPTIONS="%s"\nBACKSPACE="guess"\n' \
      "$layouts" "$variants" "$options" | sudo tee /etc/default/keyboard >/dev/null
  elif command -v localectl >/dev/null; then
    sudo localectl --no-convert set-x11-keymap "$layouts" "" "$variants" "$options" \
      && sudo localectl --no-convert set-keymap us \
      || echo "warning: localectl failed, keyboard layout not configured" >&2
  fi
}

# Ubuntu servers with wifi: netplan hands the network to NetworkManager
setup_networkmanager() {
  local f=/etc/netplan/99-renderer.yaml
  command -v netplan >/dev/null && compgen -G '/sys/class/net/wl*' >/dev/null || return 0
  [[ -f $f ]] && return 0
  install_pkgs network-manager wpasupplicant
  printf 'network:\n  version: 2\n  renderer: NetworkManager\n' | sudo install -m 600 /dev/stdin "$f"
  echo "NetworkManager takes over the network at the next reboot"
}

main() {
  local repo=https://github.com/xarxaxdev/dotfiles dir=$HOME/dotfiles
  install_base_pkgs
  setup_ddcutil
  install_yay
  install_aur_pkgs
  install_tailscale
  stow_dotfiles "$repo" "$dir"
  enable_timers
  setup_git_profiles
  desktop_settings "$dir"
  setup_pinetab2
  setup_nitro
  setup_kde_shortcuts
  build_coc "$dir"
  setup_keyboard
}
main "$@"
