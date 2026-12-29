#!/usr/bin/env bash
# Draw, save, plot, open again and check, with AutoCAD's own console engine (no window needed).
set -uo pipefail
here="$(dirname "$(readlink -f "$0")")"
source "$here/../../lib/common.sh"
export WINEPREFIX="${INV_PREFIX:-$HOME/.wine-autocad2027}" WINEDEBUG=-all
wine="$(ls -d "${XDG_DATA_HOME:-$HOME/.local/share}"/inventor-on-linux/winum-*/bin/wine | sort -V | tail -1)"
out="$(readlink -f "$WINEPREFIX/dosdevices/d:")/cad-test"
mkdir -p "$out"; rm -f "$out"/part.*; cp "$here"/*.scr "$out/"
cd "$out" || die "cannot open $out"   # a folder on a Wine drive: outside of one, AutoCAD cannot load its template
console() { timeout 120 "$wine" 'C:\Program Files\Autodesk\AutoCAD 2027\accoreconsole.exe' "$@" /l en-US 2>/dev/null </dev/null | tr -d '\0\b\r'; }
# the console engine switches AutoCAD's file dialogs off for good (FILEDIA): put the value back
key='HKCU\Software\Autodesk\AutoCAD\R26.0\ACAD-A101:409\FixedProfile\General Configuration'
filedia="$("$wine" reg query "$key" /v FileDialog 2>/dev/null | tr -d '\r' | awk '/FileDialog/{print $3}')"
restore() { "$wine" reg add "$key" /v FileDialog /t REG_DWORD /d "$((${filedia:-1}))" /f >/dev/null 2>&1; }
trap restore EXIT
console /s 'D:\cad-test\draw.scr' > "$out/draw.log"
console /i 'D:\cad-test\part.dwg' /s 'D:\cad-test\check.scr' > "$out/check.log"
status=0
check() { if "${@:2}"; then echo "ok    $1"; else echo "FAIL  $1"; status=1; fi; }
check "drawing saved" test -s "$out/part.dwg"
check "opened again with every object" grep -q '^RESULT entities=8 solids=1 layer=yes' "$out/check.log"
check "3D boolean has the right volume" grep -qE 'Volume: +65575\.2' "$out/check.log"
check "PDF plotted" grep -qa '^%PDF' "$out/part.pdf"
exit $status
