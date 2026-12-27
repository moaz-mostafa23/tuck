#!/bin/bash
# Tests capture and paste with real key events in TextEdit and a throwaway Chrome profile.
# Takes about 20 seconds; keep your hands off the keyboard. Uses scratch data, not ~/.tuck.
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"; app=build/TuckTest.app
mkdir -p "$work/web" "$work/home"
printf 'Tuck self test: first line.\nالسطر الثاني للتجربة' > "$work/native.txt"
cat > "$work/web/index.html" <<'HTML'
<!doctype html><meta charset=utf-8><title>Tuck web test</title>
<p id=t>Text selected on a web page.</p><input id=p type=password value=not-a-real-password>
<script>
addEventListener('load', () => getSelection().selectAllChildren(t))
addEventListener('keydown', e => {
  if (e.code == 'KeyX') getSelection().removeAllRanges()
  if (e.code == 'KeyP') { e.preventDefault(); p.focus(); p.select() }
})
</script>
HTML

swift build
rm -rf "$app"; cp -R ~/Applications/Tuck.app "$app"
cp "$(swift build --show-bin-path)/Tuck" "$app/Contents/MacOS/Tuck"
identity="$(security find-identity -v -p codesigning | awk '/^ *1\)/ {print $2}')"
codesign --force --sign "${identity:--}" "$app"

(cd "$work/web" && exec python3 -m http.server 8765 --bind 127.0.0.1 >/dev/null 2>&1) & server=$!
trap 'kill $server 2>/dev/null; rm -rf "$app" "$work"; open ~/Applications/Tuck.app' EXIT
pkill -x Tuck || true
sleep 0.6
open -n "$app" --env TUCK_HOME="$work/home" --env TUCK_SELFTEST="$work"
for _ in $(seq 1 45); do sleep 1; grep -q '^END' "$work/log.txt" 2>/dev/null && break; done
cat "$work/log.txt"; echo
! grep -qE '^(FAIL|STOPPED)' "$work/log.txt"
