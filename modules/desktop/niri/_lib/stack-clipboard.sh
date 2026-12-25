# Join the two newest images in DMS's clipboard history and copy the result
# back to the clipboard. Older image first: on top by default, on the left
# with `--side`.
append=-append
[ "${1:-}" = "--side" ] && append=+append

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

mapfile -t ids < <(dms clipboard search --images --json -l 2 | jq -r '.entries[].id')
if [ "${#ids[@]}" -lt 2 ]; then
  notify-send "Stack clipboard" "Need two images in the clipboard history."
  exit 1
fi

# entries come newest first; `get` prints the image base64-encoded
dms clipboard get "${ids[1]}" | base64 -d >"$tmp/first"
dms clipboard get "${ids[0]}" | base64 -d >"$tmp/second"

magick "$tmp/first" "$tmp/second" -background none -gravity center "$append" +repage png:- | wl-copy --type image/png
notify-send "Stack clipboard" "Two screenshots joined and copied."
