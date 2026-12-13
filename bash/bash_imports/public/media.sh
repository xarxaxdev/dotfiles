alias yt-dlp='yt-dlp --geo-bypass -R 3 -S res:720,vcodec:h264,ext:mp4:m4a'
alias yt-dlp_music='command yt-dlp --geo-bypass -R 3 --extract-audio --audio-format mp3'

# REMEMBER TO RUN CMUS_LIBRARY WHILE CMUS is running
cmus_library() {
  if pgrep -x cmus > /dev/null; then
    cmus-remote -C "clear" && cmus-remote -C "add $HOME/Music/"
  else
    echo "cmus is not running. It has to be to reload & clean the library"
  fi
}
alias update_cmus_library=cmus_library

webp_to_png() {
    local f
    for f in *.webp; do [[ -e $f ]] && ffmpeg -i "$f" "${f%.webp}.png"; done
}

strip_mp3_metadata() {
    local file=$1
    local tmp="${file%.mp3}_clean.mp3"

    [[ -f $file ]] || { echo "File not found: $file" >&2; return 1; }

    ffmpeg -i "$file" -map 0:a -c copy -map_metadata -1 -id3v2_version 0 "$tmp" && mv -- "$tmp" "$file"
}

# usage: resample_16k  (reads ./in, writes ./out)
resample_16k() {
    find in -type f -iname '*.wav' -print0 | xargs -0 -r -P 4 -I{} sh -c '
        o="out/${1#in/}"
        mkdir -p "$(dirname "$o")"
        ffmpeg -nostdin -hide_banner -loglevel error -y -i "$1" -ar 16000 -ac 1 -c:a pcm_s16le "$o"
    ' sh {}
}

leanify_pdf() {
    gs -sDEVICE=pdfwrite -dPDFSETTINGS=/ebook -o "leaned_$(basename "$1")" "$1"
}
