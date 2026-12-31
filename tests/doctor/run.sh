#!/usr/bin/env bash
# Exercise the real doctor entry point without CAD programs, Wine or personal data.
set -euo pipefail
here=$(dirname "$(readlink -f "$0")")
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/private-user-home" XDG_DATA_HOME="$tmp/data with spaces"
export COL_DATA="$XDG_DATA_HOME/cad-on-linux" SWL_DATA="$XDG_DATA_HOME/solidworks-linux"
export INV_WINE_HOME="$XDG_DATA_HOME/inventor-on-linux"
export PATH="$tmp/bin:$PATH"
unset INV_PREFIX INV_WINE SWL_WINE_DIR SWL_SW_YEAR WINEPREFIX SWL_ALLOW_SYSTEM_WINE
mkdir -p "$HOME" "$tmp/bin"
# A fake dpkg-query makes the report independent of the machine's installed packages.
cat > "$tmp/bin/dpkg-query" <<'MOCK'
#!/bin/sh
case "$1" in
    -S) [ "${DOCTOR_TEST_NO_OWNER:-0}" != 1 ] && printf 'wine: %s\n' "$3" ;;
    -W) case "$2" in
        *Version*) [ "$3" = wine ] && printf 'installed\t1:10.0~repack-4\n' ;;
        *) printf installed ;;
    esac ;;
esac
MOCK
chmod +x "$tmp/bin/dpkg-query"

report() { bash "$here/../../scripts/doctor.sh"; }
require() { grep -Fxq -- "$1" <<< "$output" || { printf 'Missing: %s\n%s\n' "$1" "$output" >&2; exit 1; }; }
refuse() { if grep -Fq -- "$1" <<< "$output"; then printf 'Unexpected: %s\n%s\n' "$1" "$output" >&2; exit 1; fi; }
# No path or program found should still yield a useful hardware report.
output=$(report)
require 'AutoCAD:  not found'
require 'SOLIDWORKS: not found'
refuse 'private-user-home'

# A synthetic app's existence, not its prefix name, is the installed release evidence.
acad="$HOME/.wine-autocad2027/drive_c/Program Files/Autodesk/AutoCAD 2027"
mkdir -p "$acad" "$HOME/.wine-autocad2026/drive_c"
touch "$acad/acad.exe"
mkdir -p "$INV_WINE_HOME/winum-11.23-1-x86_64/bin" "$INV_WINE_HOME/winum-11.22-2-x86_64/bin" "$INV_WINE_HOME/winum-11.99-9-x86_64/bin"
mkdir -p "$COL_DATA/upstream/autodesk/wine"
printf 'WINUM_VERSION=11.23\nWINUM_BUILD=1\n' > "$COL_DATA/upstream/autodesk/wine/version.env"
# Never execute these. If accidentally started, they write a sentinel.
cat > "$tmp/bin/wine" <<'MOCK'
#!/bin/sh
touch "$HOME/WINE-WAS-RUN"
printf 'wine-10.0 (private-user-name)\n'
MOCK
chmod +x "$tmp/bin/wine"
cp "$tmp/bin/wine" "$INV_WINE_HOME/winum-11.23-1-x86_64/bin/wine"
cp "$tmp/bin/wine" "$INV_WINE_HOME/winum-11.22-2-x86_64/bin/wine"
output=$(report)
require 'AutoCAD:  2027 (Wine: winum-11.23-1)'
require 'Wine:     winum-11.22-2 (AutoCAD bundle)'
require 'Wine:     winum-11.23-1 (AutoCAD bundle)'
require 'Wine:     wine-10.0 (system package)'
refuse '2026 (Wine:'
refuse 'winum-11.99-9'
refuse 'private-user-name'
[[ ! -e "$HOME/WINE-WAS-RUN" ]]

# Custom prefix and Wine directory, plus a separate older standard release.
export INV_PREFIX="$tmp/custom autocad prefix"
mkdir -p "$INV_PREFIX/drive_c/Program Files/Autodesk/AutoCAD 2025"
touch "$INV_PREFIX/drive_c/Program Files/Autodesk/AutoCAD 2025/acad.exe"
export SWL_WINE_DIR="$tmp/custom solidworks wine"
export WINEPREFIX="$tmp/custom solidworks prefix"
mkdir -p "$WINEPREFIX/drive_c/Program Files/SOLIDWORKS Corp/SOLIDWORKS" "$SWL_WINE_DIR/bin" "$SWL_DATA" "$SWL_WINE_DIR.previous/bin"
touch "$WINEPREFIX/drive_c/Program Files/SOLIDWORKS Corp/SOLIDWORKS/SLDWORKS.exe"
printf '2022\n' > "$SWL_DATA/sw-year"
cp "$tmp/bin/wine" "$SWL_WINE_DIR/bin/wine"
cp "$tmp/bin/wine" "$SWL_WINE_DIR.previous/bin/wine"
printf 'wine-11.23\nFAKE-PATCH-HASH\n' > "$SWL_WINE_DIR/.swl-build"
printf 'wine-11.20\nFAKE-PATCH-HASH\n' > "$SWL_WINE_DIR.previous/.swl-build"
extra="$HOME/.wine-custom/drive_c/Program Files/Autodesk/AutoCAD 2028"
backup="$HOME/.wine-autocad2029.old/drive_c/Program Files/Autodesk/AutoCAD 2029"
mkdir -p "$extra" "$backup"
touch "$extra/acad.exe" "$backup/acad.exe" "$HOME/.wine-custom/.odis-install-state.json" "$HOME/.wine-autocad2029.old/.odis-install-state.json"
# Inventory calls should not touch the mock data (except ordinary access time).
snapshot() {
    find "$tmp" -type f -print0 | sort -z | xargs -0 sha256sum
    find "$tmp" -printf '%m %s %T@ %p\n' | sort
}
before=$(snapshot)
output=$(report)
[[ "$before" == "$(snapshot)" ]]
require 'AutoCAD:  2028 (Wine: winum-11.23-1)'
refuse 'AutoCAD:  2029'
require 'AutoCAD:  2025 (Wine: winum-11.23-1)'
require 'AutoCAD:  2027 (Wine: winum-11.23-1)'
require 'SOLIDWORKS: 2022 (configured release; Wine: wine-11.23)'
require 'Wine:     wine-11.23 (SOLIDWORKS patched)'
require 'Wine:     wine-11.20 (SOLIDWORKS previous)'
refuse 'FAKE-PATCH-HASH'
refuse 'custom solidworks'
[[ ! -e "$HOME/WINE-WAS-RUN" ]]

# Environment overrides match launch scripts; untrusted metadata never becomes text or code.
export INV_WINE=system SWL_SW_YEAR='private-license-secret'
printf 'private-build-path\n' > "$SWL_WINE_DIR/.swl-build"
output=$(report)
require 'AutoCAD:  2025 (Wine: system wine-10.0)'
require 'SOLIDWORKS: unknown (configured release; Wine: patched version unknown)'
refuse 'private-license-secret'
refuse 'private-build-path'
[[ ! -e "$HOME/WINE-WAS-RUN" ]]

# The default release and explicit system Wine fallback remain meaningful.
unset SWL_SW_YEAR
rm -f "$SWL_DATA/sw-year" "$SWL_WINE_DIR/bin/wine"
export SWL_ALLOW_SYSTEM_WINE=1
output=$(report)
require 'SOLIDWORKS: 2026 (installer default; Wine: system wine-10.0)'
refuse 'SOLIDWORKS patched'
[[ ! -e "$HOME/WINE-WAS-RUN" ]]
# Unmanaged Wine on PATH must be reported as unknown, not probed with --version.
output=$(DOCTOR_TEST_NO_OWNER=1 report)
require 'Wine:     version unknown (system)'
require 'AutoCAD:  2025 (Wine: system version unknown)'
require 'SOLIDWORKS: 2026 (installer default; Wine: system version unknown)'
[[ ! -e "$HOME/WINE-WAS-RUN" ]]
# An AutoCAD bundle missing an executable is not installed, and an unknown
# bundle name must not leak or be mistaken for the system build.
unset INV_WINE
rm -f "$COL_DATA/upstream/autodesk/wine/version.env"
mkdir -p "$INV_WINE_HOME/winum-private-name-x86_64/bin"
cp "$tmp/bin/wine" "$INV_WINE_HOME/winum-private-name-x86_64/bin/wine"
output=$(report)
require 'Wine:     version unknown (AutoCAD bundle)'
require 'AutoCAD:  2025 (Wine: winum-11.22-2 (bundled fallback))'
refuse 'private-name'
rm -f "$INV_WINE_HOME/winum-11.23-1-x86_64/bin/wine" "$INV_WINE_HOME/winum-11.22-2-x86_64/bin/wine"
output=$(report)
require 'AutoCAD:  2025 (Wine: version unknown (bundled fallback))'
refuse 'private-name'
[[ ! -e "$HOME/WINE-WAS-RUN" ]]
# With overrides absent, the standard XDG SolidWorks location is discovered.
unset SWL_WINE_DIR WINEPREFIX SWL_DATA SWL_ALLOW_SYSTEM_WINE
default_sw="$XDG_DATA_HOME/solidworks-linux"
mkdir -p "$default_sw/prefix/drive_c/Program Files/SOLIDWORKS Corp/SOLIDWORKS" "$default_sw/wine-install/bin"
touch "$default_sw/prefix/drive_c/Program Files/SOLIDWORKS Corp/SOLIDWORKS/SLDWORKS.exe"
cp "$tmp/bin/wine" "$default_sw/wine-install/bin/wine"
printf '2022\n' > "$default_sw/sw-year"
printf 'wine-11.23\n' > "$default_sw/wine-install/.swl-build"
printf 'touch "$HOME/CONFIG-WAS-RUN"\n' > "$COL_DATA/upstream/autodesk/config.env"
output=$(report)
require 'SOLIDWORKS: 2022 (configured release; Wine: wine-11.23)'
[[ ! -e "$HOME/WINE-WAS-RUN" && ! -e "$HOME/CONFIG-WAS-RUN" ]]
printf 'doctor: all synthetic inventory checks passed\n'
