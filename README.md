# cad-on-linux

Run **AutoCAD** and **SOLIDWORKS** on Ubuntu with Wine: no virtual machine, no reboot into Windows,
and the graphics card used directly.

> **Status: early work.** The table shows only what was checked on a real machine.

| | Installs | Starts | Draw and save | Speed compared with Windows |
|---|---|---|---|---|
| AutoCAD 2027.1 | yes | yes, signs in with an education licence | yes: 2D, 3D boolean, DWG, PDF | not measured yet |
| SOLIDWORKS 2026 | not tested yet | not tested yet | not tested yet | not measured |
| SOLIDWORKS 2022 SP3.1 | yes (experiment) | yes, with a school's network licence | yes: all 59 checks of the API test, on the Intel and the NVIDIA GPU | not measured |

Test machine: Ubuntu 26.04 (GNOME, Wayland), Core i7-14650HX, Intel UHD + RTX 5060 Laptop.

![SOLIDWORKS 2022 on Ubuntu with the 600-component test assembly](docs/images/solidworks-2022.png)

*SOLIDWORKS 2022 on the RTX 5060 with the 600-component test assembly (right side of the window cropped).*

![AutoCAD 2027 on Ubuntu with an empty drawing](docs/images/autocad-2027.png)

*AutoCAD 2027, signed in with an education licence (account name removed from the picture).*

## Install

You need your own licence and installation files. Nothing of Autodesk or Dassault Systèmes is in this
repository, and nothing here changes or bypasses their licensing.

```bash
git clone https://github.com/Zaz1324/cad-on-linux
cd cad-on-linux
./install.sh deps
```

### AutoCAD 2027

```bash
./install.sh autocad ~/Downloads/Create_Installer_ACD_2027_1_1_English_WIN64.exe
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

### SOLIDWORKS 2022

This is the version that was tested here. It installs from a folder with the complete installation files:
`setup.exe`, `sldim` and `swwi` must be in it.

```bash
./install.sh solidworks ~/solidworks-2022 --no-addins --no-3dexperience
./install.sh solidworks-server PORT@HOST
./run.sh solidworks
```

- The first command shows where the licence agreement is, asks if you accept it, and asks for your serial
  number. It also builds a patched Wine, which took about half an hour on three efficiency cores.
- The second command is only for a network licence from a school or company. The computer must reach that
  server, so away from the campus or office you may need its VPN.
- `--no-addins` leaves out Flow Simulation, Plastics and CAM. They have not been tried with 2022.
- Plan for about 40 GB: 17 GB of installation files and 23 GB for Wine and the installed program.
- `patches/solidworks/0002` and `0003` were added after the first installation and tested on it one by one.
  A new installation from start to finish with all patches has not been done yet.

### SOLIDWORKS 2026

The version the upstream project supports. It has not been tried here.

```bash
./install.sh solidworks ~/Downloads/SolidWorksSetup.exe
```

## Speed

`benchmark/autocad-bench.lsp` is one file for Windows and Linux: load it with `APPLOAD` in a saved
drawing, type `CADBENCH`, and it writes `autocad-bench.csv` next to the drawing. Median times on the
test machine under Linux, with the performance power profile:

| Test | RTX 5060 Laptop | Intel UHD |
|---|---|---|
| Create 40,000 objects | 232 ms | 231 ms |
| 100 boolean solids | 4174 ms | 4133 ms |
| Regenerate | 46 ms | 50 ms |
| Zoom out and in | 15 ms | 17 ms |
| 72 views around the model, realistic | 721 ms | 770 ms |
| Save | 878 ms | 948 ms |

The Windows numbers from the same machine are still missing, so nothing is claimed about the
difference yet. The goal is 10% or less.

`benchmark/solidworks-large.sh` makes eight parts and an assembly of 600 components in the running
SOLIDWORKS, and times the usual steps. SOLIDWORKS 2022 on the test machine, balanced power profile:

| 600 components, fully loaded | RTX 5060 Laptop | Intel UHD |
|---|---|---|
| Rotate by one step, shaded | 13 ms | 48 ms |
| Redraw, shaded | 8 ms | 55 ms |
| Redraw, shaded with edges | 37 ms | 119 ms |
| Open the assembly after a fresh start | 2.7 s | 2.7 s |

Adding one more part to it took 0.73 s, because Wine drew the scroll bars of the feature tree again for
every component. With `patches/wine/0901` and `0902` it takes 0.21 s. The parts are simple and have no
mates, so real assemblies of this size will be slower.

Check an installation with `tests/autocad/run.sh`: it draws, saves, opens the file again and plots.

## Known problems

- The first start, before signing in, showed a white start page and a ribbon cut off at the bottom.
  Both were gone after signing in.
- SOLIDWORKS says "Cannot find license file (-1,359,2)" with a network licence until it knows the
  licence server: `./install.sh solidworks-server PORT@HOST`. On a Windows computer that has it, the
  address is `SW_D_LICENSE_FILE` in `HKLM\Software\FLEXlm License Manager`.
- SOLIDWORKS on a laptop's NVIDIA GPU showed a black graphics area: Wine copied each picture before the
  driver had delivered it. `patches/wine/0900` repairs it (RTX 5060, driver 595.112, Xwayland), and
  `tests/solidworks/gl-child-window.c` checks it.
- SOLIDWORKS on the Intel UHD graphics is slow. A small assembly takes about 38 ms to redraw and 75 ms
  to rotate by one step; on the RTX 5060 it is 7 and 15 ms. How that compares to Windows is not known yet.
- SOLIDWORKS 2022 showed an empty licence agreement and an empty Resources pane: the prefix is created with
  Wine's HTML component disabled, so `.htm` files were unknown. `patches/solidworks/0003` registers it, and
  `tests/solidworks/web-pane.c` checks it. For an older installation run this once for `system32` and once
  for `syswow64`: `wine 'C:\windows\system32\regsvr32.exe' 'C:\windows\system32\mshtml.dll'`.
- SOLIDWORKS 2022's own installer breaks the 64-bit registration of `oleaut32.dll` under Wine, and
  macros and API programs then cannot connect. `patches/solidworks/0002` repairs it.
- AutoCAD sees only the folder `~/Inventor` (drive D:) and its own drive C:.

## Help

`scripts/doctor.sh` reports installed AutoCAD releases, the SOLIDWORKS release selected by its
installer, and the available Wine builds, without starting a program or Wine. AutoCAD's year comes
from the installed executable's folder; SOLIDWORKS uses the configured year or the installer's
default (2026), not an independently verified file version. Wine build versions come from bundle
names, SOLIDWORKS build metadata or an owning system package; missing version data is reported as
unknown. It checks the usual installation locations and environment overrides (for example
`INV_PREFIX`, `INV_WINE_HOME`, `SWL_DATA` and `WINEPREFIX`). AutoCAD selection is the default or
the environment override; it does not execute a local `config.env` to discover custom settings.
It does not print prefix paths, licence information or user names.

Reports from other computers are the most useful contribution now. Open tasks are in the issues marked
[help wanted](https://github.com/Zaz1324/cad-on-linux/labels/help%20wanted) and
[good first issue](https://github.com/Zaz1324/cad-on-linux/labels/good%20first%20issue), and
[CONTRIBUTING.md](CONTRIBUTING.md) explains how to start.

## Credits

This project adds Ubuntu support, hybrid graphics and measurements on top of the work of others:

- [Autodesk-Inventor-for-Linux](https://github.com/Harvi654/Autodesk-Inventor-for-Linux) and
  [winum](https://github.com/Harvi654/winum) (AutoCAD installer and its Wine)
- [solidworks-linux](https://github.com/DavidsPaics/solidworks-linux) (SOLIDWORKS installer and Wine patches)
- [Wine](https://www.winehq.org)

They are downloaded at pinned commits, not copied here. Scripts are MIT ([LICENSE](LICENSE));
the patches in `patches/wine` are LGPL-2.1-or-later like Wine itself ([COPYING.LIB](patches/wine/COPYING.LIB)).
Not affiliated with Autodesk or Dassault Systèmes. AutoCAD and SOLIDWORKS are their trademarks.
