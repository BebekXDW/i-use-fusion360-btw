# i use fusion360 btw

A Fusion 360 patch for Arch on Hyprland: a script that installs Autodesk Fusion 360 under Wine (GE-Proton),
with a patched display driver that fixes the graphics bugs you otherwise get on Hyprland/XWayland.

| Without the patch | Fix |
|---|---|
| The 3D view goes black, for example when a menu or side panel opens | Wine waits for the finished frame before it copies it ([0001](patches/0001-winex11-wait-for-presented-frame.patch)) |
| The Browser panel is black or shows leftover rows | See-through windows are no longer cut to shape, which XWayland does not display correctly ([0002](patches/0002-winex11-input-shape-for-alpha-windows.patch)) |
| The right-click menu flickers when the mouse moves | Same as above |

No Autodesk software is included. The installer downloads Fusion from Autodesk, and you need your own Autodesk account.
Not affiliated with Autodesk.

## Tested on

One computer: Arch Linux, Hyprland 0.57 (XWayland), NVIDIA RTX 5080 (driver 620), Fusion 2707.1.38, GE-Proton11-18.
Other distributions, desktops and AMD/Intel graphics may work but are **not tested**.

## Install

You need an x86_64 PC with working Vulkan, XWayland and at least 15 GB free on a Linux file system.

```sh
sudo pacman -S --needed git curl python libxdamage vulkan-icd-loader xorg-xwayland xdg-utils
git clone https://github.com/BebekXDW/i-use-fusion360-btw.git
cd i-use-fusion360-btw
./install.sh
```

Don't run `install.sh` as root. It:

1. downloads GE-Proton11-18 and checks its checksum
2. replaces one file in that private copy, `winex11.so`, with the patched one
3. creates a separate Wine prefix and installs Microsoft WebView2 and Fusion in it, from Microsoft and Autodesk
4. adds a menu entry, the `fusion360` command and a handler for the sign-in link

Everything is in `~/.local/share/fusion360-linux`. Your system's Wine, Steam and other prefixes are not changed.
If a download fails, run `./install.sh` again: it continues where it stopped.

| Option | |
|---|---|
| `--dir FOLDER` | install somewhere else |
| `--driver FILE` | use a driver you built yourself |
| `--no-desktop` | no menu entry, commands or sign-in handler |

### First start

Open **Autodesk Fusion 360** from the menu, or run `fusion360`. Sign-in opens in your browser. When the browser asks to
open an `adskidmgr` link, allow it: that hands the sign-in back to Fusion.

`fusion360 --stop` force-closes Fusion if it hangs. Unsaved work is lost.

### Hyprland

Add the rules from [extras/hyprland.lua](extras/hyprland.lua) to your Lua config. They turn off effects on Fusion's small
floating windows and stop the mouse from taking focus, which closes menus.

### Installing on an NTFS drive

A Wine prefix does not work directly on NTFS. Put an ext4 image on the drive instead (example: 100 GB; change the paths):

```sh
fallocate -l 100G /mnt/DRIVE/fusion.img      # if this is not supported: truncate -s 100G
mkfs.ext4 -m 1 -E root_owner=$(id -u):$(id -g) /mnt/DRIVE/fusion.img
mkdir -p ~/fusion && sudo mount -o loop,noatime /mnt/DRIVE/fusion.img ~/fusion
./install.sh --dir ~/fusion/app
```

To mount it at every start, add a line to `/etc/fstab` with `loop,noatime,nofail,x-systemd.requires-mounts-for=/mnt/DRIVE`.

## Build the driver yourself

`prebuilt/winex11.so` is GE-Proton11-18's own Wine source plus the two patches. To build it instead of trusting mine:

```sh
sudo pacman -S --needed base-devel git python perl freetype2 libx11 libxext libxi libxrandr libxcursor \
    libxcomposite libxfixes libxrender libxinerama libxxf86vm vulkan-headers
./build-driver.sh ~/fusion-build
./install.sh --driver ~/fusion-build/winex11.so
```

It only fits GE-Proton11-18. The installer refuses any other version.

## Problems

- **"Read-Only" on a new design:** that is Fusion's Personal licence, which allows 10 editable documents. Make one read-only first.
- **A dialog has a grey layer and takes no clicks:** press Esc. This is a known Wine problem that is not fixed here.
- **Wrong graphics card:** put `export DXVK_FILTER_DEVICE_NAME="part of the card's name"` in `local.env` in the install folder.
- **Logs** are in `logs/` in the install folder. Look through them before you post them: they can contain file and account names.

Not tested yet: Save and Open dialogs, CAM/simulation, 3D mice.

## Uninstall

```sh
./uninstall.sh
```

This also deletes files that you saved only inside the Wine prefix. Designs in Autodesk's cloud stay.

## Credits and licences

- `wait_present_damage()` in patch 0001 comes from
  [designgears/Autodesk-Fusion-360-for-Linux](https://github.com/designgears/Autodesk-Fusion-360-for-Linux) ([MIT](licenses/designgears-MIT.md)).
- [GE-Proton](https://github.com/GloriousEggroll/proton-ge-custom), [Wine](https://www.winehq.org) and
  [DXVK](https://github.com/doitsujin/dxvk) do the actual work.
- The patches and `prebuilt/winex11.so` are under Wine's licence, [LGPL 2.1 or later](licenses/LGPL-2.1.txt). Their source is
  the GE-Proton11-18 tag plus `patches/`; `build-driver.sh` fetches and builds it.
- The scripts are under the [MIT licence](LICENSE).
