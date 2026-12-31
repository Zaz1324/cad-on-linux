#!/usr/bin/env bash
# Print the facts a hardware report needs. Changes nothing, prints no serial numbers or user names.
set -uo pipefail
source "$(dirname "$(readlink -f "$0")")/../lib/common.sh"
. /etc/os-release
printf 'OS:       %s, kernel %s\n' "$PRETTY_NAME" "$(uname -r)"
printf 'Desktop:  %s (%s)\n' "${XDG_CURRENT_DESKTOP:-?}" "${XDG_SESSION_TYPE:-?}"
printf 'CPU:      %s\n' "$(sed -n 's/^model name.*: //p' /proc/cpuinfo | head -1)"
printf 'Memory:   %s\n' "$(awk '/MemTotal/{printf "%.0f GiB", $2/1048576}' /proc/meminfo)"
lspci 2>/dev/null | sed -nE 's/.*(VGA|3D|Display)[^:]*: /GPU:      /p'
command -v nvidia-smi >/dev/null && printf 'NVIDIA:   driver %s\n' "$(nvidia-smi --query-gpu=driver_version --format=csv,noheader 2>/dev/null | head -1)"
command -v glxinfo >/dev/null && printf 'OpenGL:   %s\n' "$(glxinfo -B 2>/dev/null | sed -n 's/^OpenGL renderer string: //p')"
printf 'Free:     %s in %s\n' "$(df -h --output=avail "$HOME" | tail -1 | tr -d ' ')" '$HOME'
if missing=$("$(dirname "$(readlink -f "$0")")/deps-ubuntu.sh" --check); then echo 'Packages: complete'
else echo "Packages: $(wc -l <<< "$missing") missing, run ./install.sh deps"; fi

# Read only the version metadata that the pinned installers write. Do not source
# their config.env/common.sh files (which configure Wine), run Wine, or read the
# registry. Only expected release tokens are ever put into the report.
version_token() {
    [[ "$1" =~ ^wine-[0-9]{1,3}(\.[0-9]{1,3}){1,3}(-rc[0-9]{1,3})?$ ]]
}

system_wine=unavailable
if wine_bin=$(command -v wine) && [[ -f "$wine_bin" && -x "$wine_bin" ]]; then
    system_wine='version unknown'
    # Wine on PATH might be a manual install. Use package metadata only if the
    # executable (or its symlink) is actually owned by a Wine package.
    for candidate in "$(readlink -f "$wine_bin")" "$wine_bin"; do
        # Package lookup accepts glob patterns; a literal unusual PATH entry
        # must not get attributed to some other installed binary.
        case "$candidate" in *'*'*|*'?'*|*'['*|*']'*) continue ;; esac
        owner=$(dpkg-query -S -- "$candidate" 2>/dev/null) || continue
        owner=${owner%%: *}
        [[ "$owner" =~ ^wine[a-z0-9.-]*(:[a-z0-9]+)?$ ]] || continue
        if package_info=$(dpkg-query -W -f='${db:Status-Status}\t${Version}' "$owner" 2>/dev/null) &&
           [[ "$package_info" =~ ^installed$'\t'([0-9]+:)?([0-9]{1,3}(\.[0-9]{1,3}){1,3}(-rc[0-9]{1,3})?)([~+-].*)?$ ]]; then
            system_wine="wine-${BASH_REMATCH[2]}"
            printf 'Wine:     %s (system package)\n' "$system_wine"
            break
        fi
    done
    [[ "$system_wine" != 'version unknown' ]] || printf 'Wine:     %s (system)\n' "$system_wine"
fi

wine_home="${INV_WINE_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/inventor-on-linux}"
# Bundled winum and legacy wine-inventor releases have versioned directories.
# Require the executable too, so incomplete downloads do not count as builds.
ac_fallback=
for kind in winum wine-inventor; do
    # The pinned upstream fallback checks winum first and then wine-inventor,
    # version-sorted within each family, taking the first executable.
    while IFS= read -r -d '' dir; do
        [[ -f "$dir/bin/wine" && -x "$dir/bin/wine" ]] || continue
        name=${dir##*/}; name=${name%-x86_64}
        [[ "$name" =~ ^(winum|wine-inventor)-[0-9]{1,3}(\.[0-9]{1,3}){1,3}(-rc[0-9]{1,3})?-[0-9]{1,4}$ ]] || name='version unknown'
        printf 'Wine:     %s (AutoCAD bundle)\n' "$name"
        [[ -n "$ac_fallback" ]] || ac_fallback=$name
    done < <(printf '%s\0' "$wine_home/$kind-"*-x86_64 | sort -zV)
done

ac_wine="system $system_wine"
if [[ "${INV_WINE:-auto}" != system ]]; then
    pin="$COL_DATA/upstream/autodesk/wine/version.env"
    winum_ver='' winum_build=''
    if [[ -f "$pin" && ! -L "$pin" ]]; then
        winum_ver=$(sed -n 's/^WINUM_VERSION=//p' "$pin")
        winum_build=$(sed -n 's/^WINUM_BUILD=//p' "$pin")
    fi
    if [[ "$winum_ver" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){1,3}(-rc[0-9]{1,3})?$ && "$winum_build" =~ ^[0-9]{1,4}$ &&
          -f "$wine_home/winum-$winum_ver-$winum_build-x86_64/bin/wine" &&
          -x "$wine_home/winum-$winum_ver-$winum_build-x86_64/bin/wine" ]]; then
        ac_wine="winum-$winum_ver-$winum_build"
    elif [[ -n "$ac_fallback" ]]; then
        ac_wine="$ac_fallback (bundled fallback)"
    elif [[ "${INV_WINE:-auto}" == bundled ]]; then
        ac_wine=unavailable
    fi
fi

# The upstream AutoCAD profile uses acad.exe in a release-named folder.
# Check default prefixes, custom INV_PREFIX, and other ODIS-managed prefixes.
# Never print a prefix path, and don't count multiple copies of a release twice.
declare -A autocad_years=()
for prefix in "${INV_PREFIX:-}" "$HOME"/.wine-autocad20[0-9][0-9] "$HOME"/.wine-*/.odis-install-state.json; do
    if [[ "$prefix" == */.odis-install-state.json ]]; then
        [[ -f "$prefix" ]] || continue
        prefix=${prefix%/.odis-install-state.json}
    fi
    [[ -n "$prefix" && -d "$prefix/drive_c" ]] || continue
    case "${prefix##*/}" in *.backup*|*.bak|*.old|*-old) continue ;; esac
    for exe in "$prefix/drive_c/Program Files/Autodesk/AutoCAD "20[0-9][0-9]/acad.exe; do
        [[ -f "$exe" ]] || continue
        year=${exe%/acad.exe}; year=${year##* }
        autocad_years[$year]=1
    done
done
if ((${#autocad_years[@]})); then
    while IFS= read -r year; do printf 'AutoCAD:  %s (Wine: %s)\n' "$year" "$ac_wine"; done < <(printf '%s\n' "${!autocad_years[@]}" | sort -n)
else
    echo 'AutoCAD:  not found'
fi

# SOLIDWORKS uses one prefix and a separate patched Wine install, with an
# optional previous build preserved by the updater. .swl-build's first line
# is the Wine tag chosen by the builder; the second (patch hash) is unnecessary.
swl_data="${SWL_DATA:-${XDG_DATA_HOME:-$HOME/.local/share}/solidworks-linux}"
swl_wine_dir="${SWL_WINE_DIR:-$swl_data/wine-install}"
swl_wine=unavailable
for label in patched previous; do
    dir="$swl_wine_dir"; [[ "$label" != previous ]] || dir+=.previous
    [[ -f "$dir/bin/wine" && -x "$dir/bin/wine" ]] || continue
    swl_version=
    if [[ -f "$dir/.swl-build" && ! -L "$dir/.swl-build" ]]; then
        IFS= read -r -n 128 swl_version < "$dir/.swl-build" || true
    fi
    version_token "$swl_version" || swl_version='version unknown'
    printf 'Wine:     %s (SOLIDWORKS %s)\n' "$swl_version" "$label"
    if [[ "$label" == patched ]]; then
        swl_wine=$swl_version
        [[ "$swl_version" != 'version unknown' ]] || swl_wine='patched version unknown'
    fi
done
if [[ "$swl_wine" == unavailable && "${SWL_ALLOW_SYSTEM_WINE:-0}" == 1 ]]; then swl_wine="system $system_wine"; fi
if [[ -f "${WINEPREFIX:-$swl_data/prefix}/drive_c/Program Files/SOLIDWORKS Corp/SOLIDWORKS/SLDWORKS.exe" ]]; then
    swl_year=${SWL_SW_YEAR:-}
    release_label='configured release'
    if [[ -z "$swl_year" && -f "$swl_data/sw-year" && ! -L "$swl_data/sw-year" ]]; then
        IFS= read -r -n 128 swl_year < "$swl_data/sw-year" || true
    elif [[ -z "$swl_year" && ! -e "$swl_data/sw-year" && ! -L "$swl_data/sw-year" ]]; then
        swl_year=2026; release_label='installer default'
    fi
    [[ "$swl_year" =~ ^20[0-9][0-9]$ ]] || swl_year=unknown
    printf 'SOLIDWORKS: %s (%s; Wine: %s)\n' "$swl_year" "$release_label" "$swl_wine"
else
    echo 'SOLIDWORKS: not found'
fi
