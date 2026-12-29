# cad-on-linux

Run **AutoCAD** and **SOLIDWORKS** on Ubuntu with Wine: no virtual machine, no reboot into Windows,
and the graphics card used directly.

> **Status: early work.** The table shows only what was checked on a real machine.

| | Installs | Starts | Draw and save | Speed compared with Windows |
|---|---|---|---|---|
| AutoCAD 2027.1 | yes | yes, on the NVIDIA card, up to the sign-in window | not tested yet | not measured |
| SOLIDWORKS 2026 | not tested yet | not tested yet | not tested yet | not measured |
| SOLIDWORKS 2022 | experiment | not tested yet | not tested yet | not measured |

Test machine: Ubuntu 26.04 (GNOME, Wayland), Core i7-14650HX, Intel UHD + RTX 5060 Laptop.

## Install

You need your own licence and installation files. Nothing of Autodesk or Dassault Systèmes is in this
repository, and nothing here changes or bypasses their licensing.

```bash
./install.sh deps
./install.sh autocad ~/Downloads/Create_Installer_ACD_2027_1_1_English_WIN64.exe
./install.sh solidworks ~/Downloads/SolidWorksSetup.exe
```

Without root, `./install.sh tools` replaces `deps` for AutoCAD. Start it with `./run.sh autocad`: on a
laptop with two graphics cards it uses the NVIDIA one (`CAD_GPU=integrated` to save power).

AutoCAD already installed on a Windows disk in the same computer? Mount it read-only. The install
image can be rebuilt from Autodesk's download cache, with every package checked against the SHA-256
in Autodesk's manifests:

```bash
scripts/autocad-image-from-windows.py /run/media/$USER/WINDOWS ~/autocad-image
./install.sh autocad ~/autocad-image
```

## Help

Reports from other computers are the most useful contribution now: see [CONTRIBUTING.md](CONTRIBUTING.md).

## Credits

This project adds Ubuntu support, hybrid graphics and measurements on top of the work of others:

- [Autodesk-Inventor-for-Linux](https://github.com/Harvi654/Autodesk-Inventor-for-Linux) and
  [winum](https://github.com/Harvi654/winum) (AutoCAD installer and its Wine)
- [solidworks-linux](https://github.com/DavidsPaics/solidworks-linux) (SOLIDWORKS installer and Wine patches)
- [Wine](https://www.winehq.org)

They are downloaded at pinned commits, not copied here. Scripts are MIT; Wine patches are LGPL-2.1-or-later.
Not affiliated with Autodesk or Dassault Systèmes. AutoCAD and SOLIDWORKS are their trademarks.
