ytdl_pref="bestvideo[height<=480]+bestaudio/best"
download_and_play() {
  yt-dlp -f "$ytdl_pref" -P ~/Videos/ytfzf --exec "mpv $url_handler_opts" "$@"
}
url_handler=download_and_play
url_handler_opts=" --vo=kitty --vo-kitty-use-shm=yes --profile=sw-fast --really-quiet"
