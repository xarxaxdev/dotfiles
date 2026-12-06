#!/usr/bin/env bash
# bootstrap.sh - run as root on a fresh machine, then log in as xarxax and run setup.sh
# curl -fsSL https://raw.githubusercontent.com/xarxaxdev/dotfiles/main/bootstrap.sh | bash
set -euo pipefail

main() {
  local u=xarxax grp

  [[ $EUID -eq 0 ]] || { echo "run as root" >&2; return 1; }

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

  # give the new user the same ssh keys root logged in with
  install -d -m 700 -o "$u" -g "$u" /home/$u/.ssh
  if [[ -f /root/.ssh/authorized_keys ]]; then
    install -m 600 -o "$u" -g "$u" /root/.ssh/authorized_keys /home/$u/.ssh/authorized_keys
  else
    echo "warning: no /root/.ssh/authorized_keys, add a key for $u before logging out" >&2
  fi

  # disable root login over ssh (drop-in, main sshd_config stays untouched)
  mkdir -p /etc/ssh/sshd_config.d
  echo 'PermitRootLogin no' > /etc/ssh/sshd_config.d/10-no-root.conf
  sshd -t
  systemctl reload ssh 2>/dev/null || systemctl reload sshd
  sshd -T | grep -i permitrootlogin    # must print "permitrootlogin no"

  echo "done: test 'ssh $u@host' and 'sudo -v' in a second session before closing this one"
}
main "$@"
