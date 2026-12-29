#!/usr/bin/env bash
# Start an installed program.
#   ./run.sh autocad [drawing.dwg]
#   ./run.sh solidworks [part.sldprt]
# CAD_GPU=integrated keeps a laptop's NVIDIA GPU asleep. By default it is used when there is one.
set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/lib/common.sh"

select_gpu() {
    case "${CAD_GPU:-auto}" in
        integrated) return ;;
        auto|nvidia) [[ -e /proc/driver/nvidia/version ]] || return 0
            export __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only ;;
        *) die "CAD_GPU must be nvidia, integrated or auto" ;;
    esac
}

case "${1:-}" in
autocad)
    shift
    use_rootless_tools
    select_gpu
    exec bash "$COL_DATA/upstream/autodesk/scripts/launch.sh" --product autocad --year "${CAD_YEAR:-2027}" "$@" ;;
solidworks)
    shift
    # upstream chooses the integrated GPU unless told otherwise
    if [[ "${CAD_GPU:-auto}" != integrated && -e /proc/driver/nvidia/version ]]; then
        export SWL_GPU="${SWL_GPU:-nvidia}"
    fi
    exec "$COL_DATA/upstream/solidworks/bin/solidworks" "$@" ;;
*) die "usage: ./run.sh autocad [drawing.dwg] | solidworks [part.sldprt]" ;;
esac
