#!/usr/bin/env bash
# Install CAD programs on Ubuntu with Wine, from your own licensed installation files.
#
#   ./install.sh deps                 system packages (asks for your password through sudo)
#   ./install.sh tools                the few tools AutoCAD needs, without root (instead of deps)
#   ./install.sh autocad MEDIA        AutoCAD 2027: Autodesk's Create Installer .exe, or an
#                                     unpacked install image. You accept Autodesk's terms.
#   ./install.sh solidworks SETUP     SOLIDWORKS 2026: SolidWorksSetup.exe
#   ./install.sh solidworks FOLDER    a complete SOLIDWORKS installation folder. 2026 is the
#                                     version upstream supports, others are experiments.
#   ./install.sh solidworks-server PORT@HOST
#                                     the licence server, if your school or company has one
#
# Nothing here contains, downloads from third parties, or bypasses the licensing of these programs.
set -euo pipefail
here="$(dirname "$(readlink -f "$0")")"
source "$here/lib/common.sh"
[[ $EUID != 0 ]] || die "run as your normal user; sudo is used only for packages"

autodesk="$COL_DATA/upstream/autodesk"
solidworks="$COL_DATA/upstream/solidworks"

case "${1:-}" in
deps)
    "$here/scripts/deps-ubuntu.sh"
    fetch_pinned "$AUTODESK_URL" "$AUTODESK_COMMIT" "$autodesk"
    # upstream reads apt's English output ("Candidate:"), which fails in other languages
    LC_ALL=C bash "$autodesk/scripts/phase0-setup.sh" ;;
tools)
    exec "$here/scripts/tools-rootless.sh" ;;
autocad)
    [[ $# -ge 2 && -e "$2" ]] || die "give the AutoCAD download or image folder: ./install.sh autocad MEDIA"
    media="$(readlink -f "$2")"; shift 2
    fetch_pinned "$AUTODESK_URL" "$AUTODESK_COMMIT" "$autodesk"
    use_rootless_tools
    # upstream v0.5.0 cannot read the release of an unpacked AutoCAD image and assumes 2026
    if [[ -d "$media" ]]; then
        year="$(autocad_image_year "$media")"
        [[ -z "$year" ]] || export INV_YEAR="$year"
    fi
    bash "$autodesk/scripts/install.sh" --product autocad --skip-packages "$media" "$@"
    use_run_in_menu "$here" ;;
solidworks)
    [[ $# -ge 2 && -e "$2" ]] || die "give Dassault's setup file or an installation folder"
    media="$(readlink -f "$2")"; shift 2
    [[ ! -d "$media" ]] || accept_solidworks_licence "$media" "$@"
    "$here/scripts/deps-ubuntu.sh" --check >/dev/null || die "packages are missing, run: ./install.sh deps"
    fetch_pinned "$SOLIDWORKS_URL" "$SOLIDWORKS_COMMIT" "$solidworks"
    apply_patches "$solidworks" "$here"/patches/solidworks/*.patch
    # our own Wine patches are built after the ones of upstream
    rm -f "$solidworks"/wine/patches/09*.patch
    cp "$here"/patches/wine/09*.patch "$solidworks/wine/patches/"
    if [[ -d "$media" ]]; then
        year="$(solidworks_media_year "$media")"
        [[ -n "$year" ]] || die "cannot tell the SOLIDWORKS version of $media (sldim/sldim.xml)"
        [[ "$year" == 2026 ]] || warn "SOLIDWORKS $year is an experiment, only 2026 is known to work"
        data="${SWL_DATA:-${XDG_DATA_HOME:-$HOME/.local/share}/solidworks-linux}"
        mkdir -p "$data"; echo "$year" > "$data/sw-year"
        bash "$solidworks/install.sh" --no-deps --media "$media" "$@"
    else
        bash "$solidworks/install.sh" --no-deps "$@" "$media"
    fi
    use_run_in_menu "$here" ;;
solidworks-server)
    [[ -d "$solidworks" ]] || die "install SOLIDWORKS first"
    set_solidworks_server "${2:-}" ;;
*)
    sed -n '2,/^set /p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 2 ;;
esac
