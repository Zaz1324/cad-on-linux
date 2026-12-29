#!/usr/bin/env bash
# Unpack the few tools the AutoCAD installer needs into the data folder, without root.
# For computers where you cannot, or do not want to, install packages.
set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/../lib/common.sh"
root="$COL_DATA/tools/root" debs="$COL_DATA/tools/debs"
mkdir -p "$root" "$debs"
mapfile -t packages < <(apt-get -s install --no-install-recommends 7zip cabextract libodbc2 imagemagick vulkan-tools | awk '/^Inst/{print $2}')
if ((${#packages[@]})); then
    (cd "$debs" && apt-get download "${packages[@]}")
    for deb in "$debs"/*.deb; do dpkg-deb -x "$deb" "$root"; done
fi
# 7zip's commands are scripts that call /usr/lib/7zip, ImageMagick's come from update-alternatives
for tool in 7z 7za 7zr; do [[ ! -e "$root/usr/lib/7zip/$tool" ]] || ln -sfn "../lib/7zip/$tool" "$root/usr/bin/$tool"; done
for tool in magick convert identify; do [[ ! -e "$root/usr/bin/$tool-im7.q16" ]] || ln -sfn "$tool-im7.q16" "$root/usr/bin/$tool"; done
use_rootless_tools
for tool in 7z cabextract magick vulkaninfo; do command -v "$tool" >/dev/null || die "$tool is still missing"; done
7z i >/dev/null || die "7z does not run"
log "tools ready in $root"
