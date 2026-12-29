#!/usr/bin/env bash
# Remove what install.sh made.  ./uninstall.sh [--dir FOLDER]
set -euo pipefail
ROOT="${XDG_DATA_HOME:-$HOME/.local/share}/fusion360-linux"
[[ ${1:-} == --dir ]] && ROOT="$(realpath -- "$2")"
[[ -f $ROOT/bin/env.sh && -d $ROOT/prefix ]] || { echo "no installation in $ROOT" >&2; exit 1; }
echo "This closes Fusion and deletes $ROOT ($(du -sh "$ROOT" | cut -f1))."
echo "Files saved only inside it (not in Autodesk's cloud) are lost."
read -rp "Type yes to continue: " a; [[ $a == yes ]] || exit 1
"$ROOT/bin/fusion360" --stop 2>/dev/null || true; sleep 1
A="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
for f in "$HOME"/.local/bin/fusion360{,-signin} "$A"/fusion360{,-signin}.desktop; do
  grep -qF "$ROOT/bin/" "$f" 2>/dev/null && rm "$f"
  [[ -e $f || ! -e $f.before-fusion360-linux ]] || mv "$f.before-fusion360-linux" "$f"
done
rm -rf "$ROOT"; echo "Removed."
