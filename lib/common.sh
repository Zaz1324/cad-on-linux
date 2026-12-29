# shellcheck shell=bash disable=SC2034
# Shared settings and helpers. Sourced, not executed.
COL_DATA="${COL_DATA:-${XDG_DATA_HOME:-$HOME/.local/share}/cad-on-linux}"

# Upstream projects, pinned to reviewed commits.
AUTODESK_URL=https://github.com/Harvi654/Autodesk-Inventor-for-Linux.git
AUTODESK_COMMIT=efefac188c6a5faf4a76ba53398460174c4847e3   # v0.5.0
SOLIDWORKS_URL=https://github.com/DavidsPaics/solidworks-linux.git
SOLIDWORKS_COMMIT=29c1aa31ad068916a762e769c070ddcd392a7509

log()  { printf '\033[1m==>\033[0m %s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }

# fetch_pinned URL COMMIT DIR: clone, then check out exactly COMMIT.
fetch_pinned() {
    local url="$1" commit="$2" dir="$3"
    if [[ ! -d "$dir/.git" ]]; then
        mkdir -p "$(dirname "$dir")"
        git clone -q "$url" "$dir"
    fi
    [[ "$(git -C "$dir" rev-parse HEAD)" == "$commit" ]] && return
    git -C "$dir" cat-file -e "$commit^{commit}" 2>/dev/null || git -C "$dir" fetch -q origin
    git -C "$dir" checkout -q "$commit" || die "cannot check out $commit in $dir"
}

# apply_patches DIR PATCH...: put a pinned checkout into exactly the state "commit + patches".
apply_patches() {
    local dir="$1" patch; shift
    git -C "$dir" checkout -q -- .
    for patch in "$@"; do git -C "$dir" apply "$patch" || die "patch does not apply: $patch"; done
}

# solidworks_media_year DIR: the year of a SOLIDWORKS installation folder, for example 2022.
solidworks_media_year() {
    tr -d '\0' < "$1/sldim/sldim.xml" 2>/dev/null | LC_ALL=C grep -aoE '20[0-9]{2} SP[0-9]+' |
        sort | uniq -c | sort -rn | awk 'NR == 1 { print $2 }'
}

# Put the tools of scripts/tools-rootless.sh, if there are any, on the search paths.
use_rootless_tools() {
    local root="$COL_DATA/tools/root"
    [[ -d "$root/usr/bin" ]] || return 0
    export PATH="$root/usr/bin:$PATH"
    export LD_LIBRARY_PATH="$root/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
}

# autocad_image_year DIR: the release in an unpacked AutoCAD image's manifest, for example 2027.
autocad_image_year() {
    sed -n 's/.*<Release>\(20[0-9][0-9]\)<.*/\1/p' "$1"/manifest/app.acad.*.xml 2>/dev/null | head -n 1
}

# Make AutoCAD's menu entry start through run.sh, so it gets the same GPU choice and tools.
use_run_in_menu() {
    local entry
    for entry in "${XDG_DATA_HOME:-$HOME/.local/share}"/applications/autodesk-autocad-20*.desktop; do
        [[ -f "$entry" ]] || continue
        sed -i "0,/^Exec=/s|^Exec=.*|Exec=\"$1/run.sh\" autocad %f|" "$entry"
    done
}
