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
# 7zip's commands are scripts that call /usr/lib/7zip, and 7z finds 7z.so next to the path it was
# started with (a symlink does not work). ImageMagick's names come from update-alternatives.
for tool in 7z 7za 7zr; do
    [[ -e "$root/usr/lib/7zip/$tool" ]] || continue
    rm -f "$root/usr/bin/$tool"
    printf '#!/bin/sh\nexec "%s" "$@"\n' "$root/usr/lib/7zip/$tool" > "$root/usr/bin/$tool"
    chmod +x "$root/usr/bin/$tool"
done
for tool in magick convert identify; do [[ ! -e "$root/usr/bin/$tool-im7.q16" ]] || ln -sfn "$tool-im7.q16" "$root/usr/bin/$tool"; done
use_rootless_tools
for tool in 7z cabextract magick vulkaninfo; do command -v "$tool" >/dev/null || die "$tool is still missing"; done
test_dir="$(mktemp -d)"; trap 'rm -rf "$test_dir"' EXIT
echo ok > "$test_dir/in"
(cd "$test_dir" && 7z a t.7z in && rm in && 7z x t.7z) >/dev/null && [[ "$(cat "$test_dir/in")" == ok ]] ||
    die "7z cannot pack and unpack a file"
log "tools ready in $root"
