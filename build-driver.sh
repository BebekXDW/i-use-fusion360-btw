#!/usr/bin/env bash
# Build the patched winex11.so from source.  ./build-driver.sh [BUILD_FOLDER]   (needs about 3 GB)
# Result: BUILD_FOLDER/winex11.so, to be used with ./install.sh --driver BUILD_FOLDER/winex11.so
set -euo pipefail
SRC="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"; B="$(realpath -m "${1:-$SRC/build}")"; TAG=GE-Proton11-18
for t in git gcc make autoreconf patch perl python3 bison flex; do command -v $t >/dev/null || { echo "$t is missing" >&2; exit 1; }; done
mkdir -p "$B"; cd "$B"
[[ -d ge/.git ]] || git clone -q --depth 1 --branch $TAG https://github.com/GloriousEggroll/proton-ge-custom.git ge
cd ge; echo "==> Downloading the Wine sources"
git submodule update -q --init --depth 1 wine & a=$!; git submodule update -q --init --depth 1 wine-staging & b=$!; wait $a; wait $b
# GE's Wine patches revert one upstream commit, which a shallow clone lacks
git -C wine fetch -q --depth 2 origin e813ca5771658b00875924ab88d525322e50d39f
echo "==> Applying GE-Proton's own Wine patches"
# only the Wine part of GE's script: the other components are not needed for this one file
{ sed -n '1,/^}/p' patches/protonprep-valve-staging.sh
  awk '/^apply_all_in_dir\(\)/{p=1} p{print} p&&/^}/{exit}' patches/protonprep-valve-staging.sh
  awk '/### \(2\) WINE PATCHING ###/{p=1} p{print}' patches/protonprep-valve-staging.sh; } > ../prep-wine.sh
bash ../prep-wine.sh > ../prep.log 2>&1 || { tail ../prep.log; exit 1; }
! grep -E '^Hunk .*FAILED|hunks? FAILED' ../prep.log
cd wine; echo "==> Applying the Fusion patches"
for p in "$SRC"/patches/*.patch; do patch -Np1 -i "$p"; done
XDG_CACHE_HOME="$B/cache" dlls/winevulkan/make_vulkan -x vk.xml -X video.xml >/dev/null
tools/make_specfiles >/dev/null
echo "==> Building"; mkdir -p "$B/out"; cd "$B/out"
../ge/wine/configure --enable-win64 --without-mingw --disable-tests --without-gstreamer --without-ffmpeg --without-cups \
  --without-sane --without-gphoto --without-pcap --without-capi --without-opencl > ../configure.log 2>&1 || { tail ../configure.log; exit 1; }
make -j"${JOBS:-$(nproc)}" dlls/winex11.drv/winex11.so > ../make.log 2>&1 || { grep -m5 error ../make.log; exit 1; }
strip --strip-debug -o "$B/winex11.so" dlls/winex11.drv/winex11.so
echo "==> Built $B/winex11.so"
