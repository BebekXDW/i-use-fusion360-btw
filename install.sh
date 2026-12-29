#!/usr/bin/env bash
# Install Fusion 360 with the patched GE-Proton. No root, no system files, no other Wine prefix touched.
#   ./install.sh [--dir FOLDER] [--driver FILE] [--no-desktop]
#     --dir         install folder (default ~/.local/share/fusion360-linux); must be a Linux file system, not NTFS
#     --driver      use this winex11.so (from build-driver.sh) instead of the prebuilt one
#     --no-desktop  no menu entry, no commands in ~/.local/bin, no sign-in link handler
set -euo pipefail
SRC="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
ROOT="${XDG_DATA_HOME:-$HOME/.local/share}/fusion360-linux"; DRIVER="$SRC/prebuilt/winex11.so"; DESKTOP=1
while [[ $# -gt 0 ]]; do case "$1" in
  --dir) ROOT="$2"; shift 2 ;; --driver) DRIVER="$(realpath -- "$2")"; shift 2 ;; --no-desktop) DESKTOP=; shift ;;
  -h|--help) sed -n '2,6s/^# \{0,1\}//p' "$0"; exit 0 ;; *) echo "unknown option: $1" >&2; exit 2 ;; esac; done
GE=GE-Proton11-18
GE_URL="https://github.com/GloriousEggroll/proton-ge-custom/releases/download/$GE/$GE-x86_64.tar.gz"
GE_SHA=126ce7ac065fed9a239e1190e518d065db92ddd62ef37adbb07d4c4f77a221ce
STOCK_SHA=f0b309a289ec478fc0d579c499a65d7a2a28a4f0cd7c93ce4837e98b6a69811f   # winex11.so the patch was made for
say() { printf '\n==> %s\n' "$*"; }; die() { echo "ERROR: $*" >&2; exit 1; }

[[ $EUID -ne 0 ]] || die "run this as your normal user, not as root"
[[ $(uname -m) == x86_64 ]] || die "x86_64 only"
for t in curl tar python3 sha256sum realpath; do command -v $t >/dev/null || die "$t is missing"; done
grep 'libXdamage\.so\.1 .*x86-64' <<<"$(ldconfig -p 2>/dev/null)" >/dev/null || echo "WARNING: libXdamage not found; the black 3D view fix will be inactive (install libxdamage)"
mkdir -p "$ROOT"; ROOT="$(realpath "$ROOT")"
ln -s x "$ROOT/.t:" 2>/dev/null && rm "$ROOT/.t:" || die "$ROOT cannot hold a Wine prefix (NTFS/exFAT?). See 'Installing on an NTFS drive' in the README."
free=$(df -Pk "$ROOT" | awk 'NR==2{print int($4/1048576)}'); [[ $free -ge 15 ]] || die "15 GB free space needed in $ROOT, only $free GB there"
mkdir -p "$ROOT"/{downloads,logs,prefix}
[[ $DRIVER != "$SRC/prebuilt/winex11.so" ]] || (cd "$SRC/prebuilt" && sha256sum -c --quiet SHA256SUMS) || die "prebuilt/winex11.so is damaged"

U=files/lib/wine/x86_64-unix/winex11.so
if [[ ! -x $ROOT/proton/proton ]]; then
  F="$ROOT/downloads/$GE.tar.gz"
  if ! echo "$GE_SHA  $F" | sha256sum -c --status 2>/dev/null; then
    say "Downloading $GE (about 570 MB)"; curl -fL --progress-bar --retry 3 -o "$F" "$GE_URL"
    echo "$GE_SHA  $F" | sha256sum -c --quiet || die "checksum of $GE is wrong"
  fi
  say "Unpacking $GE"; mkdir -p "$ROOT/proton.new"; tar -xzf "$F" -C "$ROOT/proton.new" --strip-components=1
  mv "$ROOT/proton.new" "$ROOT/proton"; rm "$F"
fi
say "Installing the patched display driver"
[[ -f $ROOT/proton/$U.orig ]] || cp "$ROOT/proton/$U" "$ROOT/proton/$U.orig"
[[ $(sha256sum < "$ROOT/proton/$U.orig") == "$STOCK_SHA"* ]] || die "this is not the $GE the patch was built for"
install -m755 "$DRIVER" "$ROOT/proton/$U.new"; mv "$ROOT/proton/$U.new" "$ROOT/proton/$U"

rm -rf "$ROOT/bin"; cp -r "$SRC/bin" "$ROOT/bin"
chmod +x "$ROOT"/bin/fusion360 "$ROOT"/bin/fusion360-signin "$ROOT"/bin/wrap/xdg-open
source "$ROOT/bin/env.sh"; W="$PROTON_DIR/files/bin/wine"

say "Creating the Windows environment"
WINEDLLOVERRIDES="winemenubuilder.exe=" timeout 300 "$PROTON_DIR/proton" run wineboot -u >"$LOGS/prefix.log" 2>&1 || die "wineboot failed, see $LOGS/prefix.log"
r() { timeout 60 "$W" reg add "$@" /f >>"$LOGS/reg.log" 2>&1 || die "registry setting failed: $*"; }
r 'HKCU\Software\Wine' /v Version /t REG_SZ /d win10
for d in bcp47langs adpclientservice.exe winemenubuilder.exe; do r 'HKCU\Software\Wine\DllOverrides' /v $d /t REG_SZ /d ''; done
K='HKLM\Software\Microsoft\Windows NT\CurrentVersion'
r "$K" /v CurrentBuild /t REG_SZ /d 19045; r "$K" /v CurrentBuildNumber /t REG_SZ /d 19045

if ! ls -d "$WINEPREFIX/drive_c/Program Files (x86)/Microsoft/EdgeWebView/Application"/[0-9]* >/dev/null 2>&1; then
  say "Installing Microsoft WebView2 (sign-in and data panel)"
  curl -fsSL --retry 3 -o "$ROOT/downloads/WebView2Setup.exe" 'https://go.microsoft.com/fwlink/p/?LinkId=2124703'
  timeout 600 "$PROTON_DIR/proton" run "$ROOT/downloads/WebView2Setup.exe" /silent /install >"$LOGS/webview2.log" 2>&1 || true
  ls -d "$WINEPREFIX/drive_c/Program Files (x86)/Microsoft/EdgeWebView/Application"/[0-9]* >/dev/null 2>&1 || die "WebView2 did not install, see $LOGS/webview2.log"
fi
if ! fusion_dir >/dev/null; then
  say "Installing Fusion 360 from Autodesk (several GB, can take a while)"
  curl -fsSL --retry 3 -o "$ROOT/downloads/FusionClientDownloader.exe" 'https://dl.appstreaming.autodesk.com/production/installers/Fusion%20Client%20Downloader.exe'
  "$PROTON_DIR/proton" run "$ROOT/downloads/FusionClientDownloader.exe" --quiet >"$LOGS/fusion-install.log" 2>&1 || true
  fusion_dir >/dev/null || die "Fusion did not install, see $LOGS/fusion-install.log. Running install.sh again continues."
fi

if [[ -n $DESKTOP ]]; then
  say "Adding the menu entry and commands"
  A="${XDG_DATA_HOME:-$HOME/.local/share}/applications"; B="$HOME/.local/bin"; mkdir -p "$A" "$B"
  put() {  # never overwrite somebody else's file without keeping it
    if [[ -e $1 && ! -e $1.before-fusion360-linux ]] && ! grep -qF "$ROOT/bin/" "$1" 2>/dev/null; then mv "$1" "$1.before-fusion360-linux"; echo "kept your old $1 as $1.before-fusion360-linux"; fi
    cat > "$1"; }
  for c in fusion360 fusion360-signin; do printf '#!/bin/sh\nexec "%s" "$@"\n' "$ROOT/bin/$c" | put "$B/$c"; chmod +x "$B/$c"; done
  put "$A/fusion360.desktop" <<D
[Desktop Entry]
Type=Application
Name=Autodesk Fusion 360
Comment=CAD/CAM (Wine)
Exec="$ROOT/bin/fusion360" %f
Icon=applications-engineering
Categories=Graphics;Engineering;
StartupWMClass=fusion360.exe
Actions=stop;

[Desktop Action stop]
Name=Force close Fusion
Exec="$ROOT/bin/fusion360" --stop
D
  put "$A/fusion360-signin.desktop" <<D
[Desktop Entry]
Type=Application
Name=Autodesk sign-in (Fusion 360)
Exec="$ROOT/bin/fusion360-signin" %u
NoDisplay=true
MimeType=x-scheme-handler/adskidmgr;
D
  xdg-mime default fusion360-signin.desktop x-scheme-handler/adskidmgr || echo "WARNING: could not register the sign-in link handler"
  update-desktop-database "$A" 2>/dev/null || true
fi
say "Done. Start it with: $ROOT/bin/fusion360"
