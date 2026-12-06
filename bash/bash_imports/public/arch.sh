alias np='nano -w PKGBUILD'
alias sound=wiremix
# Always forget how to pin. Should learn the proper way but this is good enough 
pin_package_arch() {
    local pkg=$1
    [[ $pkg =~ ^[a-zA-Z0-9@._+-]+$ ]] || { echo "Error: invalid package name '$pkg'." >&2; return 1; }

    if pacman-conf IgnorePkg | grep -qxF -- "$pkg"; then
        echo "Package '$pkg' is already pinned."
    else
        sudo sed -i "/^\[options\]/a IgnorePkg = $pkg" /etc/pacman.conf &&
            echo "Package '$pkg' has been pinned."
    fi
}
