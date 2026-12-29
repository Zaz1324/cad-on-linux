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
