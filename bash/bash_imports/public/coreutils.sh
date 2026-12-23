alias cp="cp -i"                          # confirm before overwriting something
alias df='df -h'                          # human-readable sizes
alias free='free -m'                      # show sizes in MB
alias more=less
alias src="source ~/.bashrc; source ~/.profile"
alias vimcleanswp='rm -f -- "$XDG_CACHE_HOME"/vim/swap/*'
alias nmap="nmap --stats-every 1s"

# extract - unpack an archive based on its file extension
# usage: extract <archive>
#   tar family (.tar, .tar.*, .tgz, .tbz2, .txz)  -> tar xf
#   .zip .rar .7z .cbz .cbr                       -> 7zz x
#   .bz2 / .gz / .Z (single file)                 -> bunzip2 / gunzip / uncompress
# Extracts into the current directory; returns 1 if the file is missing or unsupported.
extract() {
  if [ ! -e "$1" ]; then
    echo "'$1' is not a valid file" >&2
    return 1
  fi
  case "$1" in
    *.tar|*.tar.*|*.tgz|*.tbz2|*.txz) tar xf "$1" ;;
    *.zip|*.rar|*.7z|*.cbz|*.cbr)     7zz x "$1" ;;
    *.bz2)            bunzip2  "$1" ;;
    *.gz)             gunzip   "$1" ;;
    *.Z)              uncompress "$1" ;;
    *) echo "'$1' cannot be extracted via ex()" >&2; return 1 ;;
  esac
}
