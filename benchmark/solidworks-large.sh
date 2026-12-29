#!/usr/bin/env bash
# Time SOLIDWORKS with a large assembly. Start it with ./run.sh solidworks and close all documents first.
#   benchmark/solidworks-large.sh [COMPONENTS]      default 600
set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/../lib/common.sh"
count="${1:-600}"
source "$COL_DATA/upstream/solidworks/lib/common.sh"
swl_use_wine
export WINEDEBUG=-all
source_file="$(dirname "$(readlink -f "$0")")/solidworks-large.cs"
library="$(find "$WINEPREFIX/drive_c/Program Files" -name SolidWorks.Interop.sldworks.dll -print -quit)"
[[ -n "$library" ]] || die "SolidWorks.Interop.sldworks.dll was not found, is SOLIDWORKS installed?"
pgrep -f 'SLDWORKS\.exe' >/dev/null || die "start SOLIDWORKS first: ./run.sh solidworks"

work="$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/cad-large.XXXXXX")"
cp "$library" "$work/"
cd "$work"
wine 'C:\windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe' /nologo /platform:x64 \
    /r:SolidWorks.Interop.sldworks.dll "/out:large.exe" "$(winepath -w "$source_file")"
wine large.exe "$(winepath -w "$work")" "$count"
echo "The assembly is still open. Its files are in $work and can be deleted."
