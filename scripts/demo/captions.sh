#!/bin/bash
# Burns the step names (steps.tsv: seconds<TAB>text, last line END) into the video, bottom left.
set -euo pipefail
in=$1 steps=$2 outfile=$3
dir=$(mktemp -d)
font=$(fc-match -f '%{file}' 'DejaVu Sans:bold')
filters=""
mapfile -t lines < "$steps"
for i in "${!lines[@]}"; do
    IFS=$'\t' read -r t text <<< "${lines[$i]}"
    [ "$text" = END ] && continue
    next=${lines[$((i + 1))]:-}
    t2=${next%%$'\t'*}; [ -n "$t2" ] || t2=99999
    printf '%s' "$((i + 1)). $text" > "$dir/$i.txt"
    filters+="drawtext=fontfile=$font:textfile=$dir/$i.txt:x=32:y=h-th-40:fontsize=24:fontcolor=white:box=1:boxcolor=black@0.55:boxborderw=12:enable='between(t,$t,$t2)',"
done
ffmpeg -loglevel error -y -i "$in" -vf "${filters%,}" -c:v libx264 -preset medium -crf 22 -pix_fmt yuv420p -movflags +faststart "$outfile"
ls -lh "$outfile"
