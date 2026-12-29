# Shared settings, sourced by the scripts beside it. ROOT is the install folder.
ROOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
PROTON_DIR="$ROOT/proton"
LOGS="$ROOT/logs"
export STEAM_COMPAT_DATA_PATH="$ROOT/prefix"
export STEAM_COMPAT_CLIENT_INSTALL_PATH="$HOME/.local/share/Steam"   # Proton wants the variable; Steam is not needed
export WINEPREFIX="$STEAM_COMPAT_DATA_PATH/pfx"
export PROTON_USE_XALIA=0 PROTON_NO_SECCOMP=1 NO_AT_BRIDGE=1
# bcp47langs off: Autodesk's sign-in program crashes on Wine's stub. ICU: use the copies Fusion ships.
export WINEDLLOVERRIDES="bcp47langs=;winhttp=b;icuuc,icuin,icudt=n,b"
# WebView2 (sign-in, data panel) cannot use its own sandbox under Wine.
export WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS="--no-sandbox --disable-direct-composition"
# On PCs with an NVIDIA card and integrated graphics, use the NVIDIA card.
[[ -e /proc/driver/nvidia/version ]] && export DXVK_FILTER_DEVICE_NAME="${DXVK_FILTER_DEVICE_NAME-NVIDIA}"
export DXVK_CONFIG="dxgi.syncInterval = 0; dxvk.tearFree = False"
export DXVK_LOG_LEVEL=info DXVK_LOG_PATH="$LOGS"
export PATH="$ROOT/bin/wrap:$PATH"      # our xdg-open
[[ -f $ROOT/local.env ]] && source "$ROOT/local.env"   # your own overrides
fusion_dir() {
  local e
  e=$(ls -t "$WINEPREFIX"/drive_c/users/steamuser/AppData/Local/Autodesk/webdeploy/production/*/Fusion360.exe 2>/dev/null | head -1)
  [[ -n $e ]] && dirname "$e"
}
