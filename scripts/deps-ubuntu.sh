#!/usr/bin/env bash
# Install what is needed to build Wine for SOLIDWORKS on Ubuntu 26.04. Uses sudo for apt only.
#   scripts/deps-ubuntu.sh [--check]     --check lists missing packages and changes nothing
set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/../lib/common.sh"

packages=(
    # toolchain
    build-essential flex bison gettext pkg-config ccache git rsync python3 curl perl
    gcc-mingw-w64-x86-64 gcc-mingw-w64-i686 g++-mingw-w64-x86-64
    # Wine: graphics, windows and input
    libgl-dev libegl-dev libvulkan-dev libwayland-dev libxkbcommon-dev libxkbregistry-dev
    libx11-dev libxext-dev libxcomposite-dev libxcursor-dev libxfixes-dev libxi-dev
    libxinerama-dev libxrandr-dev libxrender-dev libxxf86vm-dev
    libfontconfig-dev libfreetype-dev ocl-icd-opencl-dev opencl-headers
    # Wine: sound, media, devices, network
    libasound2-dev libpulse-dev libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev
    libavcodec-dev libavformat-dev libavutil-dev libsdl2-dev libudev-dev libusb-1.0-0-dev
    libcups2-dev libgphoto2-dev libsane-dev libv4l-dev libpcsclite-dev libpcap-dev
    libdbus-1-dev libgnutls28-dev libkrb5-dev libunwind-dev unixodbc-dev samba-dev
    # tools the install scripts call
    winetricks cabextract msitools 7zip mesa-utils x11-xserver-utils x11-utils psmisc
)
missing=()
for package in "${packages[@]}"; do
    [[ "$(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null)" == installed ]] || missing+=("$package")
done
if ((${#missing[@]} == 0)); then log "all packages are installed"; exit 0; fi
if [[ "${1:-}" == --check ]]; then printf '%s\n' "${missing[@]}"; exit 1; fi
log "installing ${#missing[@]} packages"
sudo apt-get update
sudo apt-get install -y --no-install-recommends "${missing[@]}"
