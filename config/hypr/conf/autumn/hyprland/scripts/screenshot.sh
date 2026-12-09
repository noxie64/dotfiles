#!/bin/bash
region=$(slurp) || exit 0

tmp=$(mktemp --suffix=.png)
grim -g "$region" - | swappy -f - -o "$tmp"

[ -s "$tmp" ] || {
    rm -f "$tmp"
    exit 0
}

dest=$(zenity --file-selection --save \
    --title="Save screenshot" \
    --filename="$HOME/Pictures/screenshot-$(date +%Y%m%d-%H%M%S).png")

if [ -n "$dest" ]; then
    mv "$tmp" "$dest"
else
    rm -f "$tmp"
fi
