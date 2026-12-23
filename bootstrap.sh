#!/usr/bin/env bash
# bootstrap.sh - run as root on a fresh machine, then log in as xarxax and run setup.sh
# wget -qO- https://raw.githubusercontent.com/xarxaxdev/dotfiles/main/bootstrap.sh | bash


set -euo pipefail

skip_boot_fsck() {
  local f=/etc/default/grub
  [[ -f $f ]] || { echo "no GRUB config, skipping"; return; }
  grep -q 'fsck.mode=skip' "$f" && return
  cp "$f" "$f.bak"
  sed -i -E 's/^(GRUB_CMDLINE_LINUX_DEFAULT=")(.*)"/\1\2 fsck.mode=skip"/' "$f"
  command -v update-grub >/dev/null && update-grub
}

ask_yn() { local a; read -rp "$1 [y/N] " a < /dev/tty; [[ $a == [yY]* ]]; }
if ask_yn "skip filesystem checks at boot (homelab with big USB disks)?"; then skip_boot_fsck; fi

main() {
  local u=xarxax grp ak key

  [[ $EUID -eq 0 ]] || { echo "run as root" >&2; return 1; }

  # refresh package lists (apt only)
  if command -v apt-get >/dev/null; then apt-get update -qq; fi

  # sudo first, so the sudo group exists (Debian: sudo, Arch: wheel)
  command -v sudo >/dev/null || { apt-get install -y sudo 2>/dev/null || pacman -S --noconfirm sudo; }
  grp=sudo; getent group sudo >/dev/null || grp=wheel

  # user + password
  id "$u" >/dev/null 2>&1 || useradd -m -s /bin/bash -G "$grp" "$u"
  passwd "$u" < /dev/tty

  # sudoers drop-in (works on Arch without editing the main sudoers file)
  echo "$u ALL=(ALL:ALL) ALL" > /etc/sudoers.d/$u
  chmod 440 /etc/sudoers.d/$u
  visudo -cf /etc/sudoers.d/$u

  # automatic security updates (Debian/Ubuntu only)
  if command -v apt-get >/dev/null; then
    apt-get install -y unattended-upgrades
    cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF
  fi


    # authorize my own key (public, from dotfiles) plus whatever root logged in with
  install -d -m 700 -o "$u" -g "$u" /home/$u/.ssh
  ak=/home/$u/.ssh/authorized_keys
  touch "$ak"

  if [[ -f /root/.ssh/authorized_keys ]]; then
    while IFS= read -r line; do
      if [[ -n $line ]] && ! grep -qxF "$line" "$ak"; then echo "$line" >> "$ak"; fi
    done < /root/.ssh/authorized_keys
  fi

  key=$(wget -qO- https://raw.githubusercontent.com/xarxaxdev/dotfiles/main/ssh/.ssh/id_ed25519.pub) || key=
  if [[ -n $key ]] && ! grep -qxF "$key" "$ak"; then echo "$key" >> "$ak"; fi

  chown "$u:$u" "$ak"; chmod 600 "$ak"
  [[ -s $ak ]] || { echo "no ssh key for $u, aborting before root login is disabled" >&2; return 1; }

  # ssh: installed, enabled, keys only, no root login
  command -v sshd >/dev/null || apt-get install -y openssh-server 2>/dev/null || pacman -S --noconfirm openssh
  systemctl enable --now ssh 2>/dev/null || systemctl enable --now sshd
  mkdir -p /etc/ssh/sshd_config.d
  rm -f /etc/ssh/sshd_config.d/10-no-root.conf
  cat > /etc/ssh/sshd_config.d/10-hardening.conf <<'EOF'
PermitRootLogin no
PasswordAuthentication no
EOF
  sshd -t
  systemctl reload ssh 2>/dev/null || systemctl reload sshd
  sshd -T | grep -iE 'permitrootlogin|passwordauthentication'   # both must say "no"


  echo "done: test 'ssh $u@host' and 'sudo -v' in a second session before closing this one"
}
main "$@"




