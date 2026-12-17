#!/usr/bin/env bash
# Build openFPGALoader with SQRL FK33 / FK35 support: upstream at the commit below plus sqrl-fk33-fk35.patch (the
# change offered upstream; once a release has it, a stock openFPGALoader does the same).
#   bash boards/sqrl-fk/openfpgaloader/build.sh            Linux:   build/openfpgaloader-linux/openFPGALoader
#   bash boards/sqrl-fk/openfpgaloader/build.sh windows    Windows: build/openfpgaloader-windows/openFPGALoader.exe
#                                                          (static, cross-compiled with MinGW-w64 on Linux or WSL)
# Packages (Debian / Ubuntu): git cmake g++ pkg-config libftdi1-dev libusb-1.0-0-dev libhidapi-dev zlib1g-dev
# libudev-dev; for windows also mingw-w64 libz-mingw-w64-dev 7zip (the build downloads and builds libusb and libftdi).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../../.." && pwd)"
UPSTREAM=https://github.com/trabucayre/openFPGALoader.git
BASE=ea44bb1beab9057da40815ef34df3e5b05938e76      # upstream master, 2026-11-28
what=${1:-linux}
SRC="$REPO/build/openfpgaloader-src"
export CMAKE_POLICY_VERSION_MINIMUM=3.5            # CMake 4 and libftdi 1.5's cmake_minimum_required (windows)

if [ ! -d "$SRC/.git" ]; then
    git clone --quiet "$UPSTREAM" "$SRC"
fi
git -C "$SRC" checkout --quiet --force "$BASE"
git -C "$SRC" clean --quiet -fdx
git -C "$SRC" apply "$HERE/sqrl-fk33-fk35.patch"
echo "openFPGALoader $BASE + sqrl-fk33-fk35.patch in $SRC"

case "$what" in
    linux)
        OUT="$REPO/build/openfpgaloader-linux"
        cmake -S "$SRC" -B "$OUT" -DCMAKE_BUILD_TYPE=Release >"$OUT.cmake.log" 2>&1 || { tail -20 "$OUT.cmake.log"; exit 1; }
        cmake --build "$OUT" --parallel "$(nproc)" >"$OUT.build.log" 2>&1 || { tail -30 "$OUT.build.log"; exit 1; }
        echo "built: $OUT/openFPGALoader"
        echo "(optional) install for all users:  sudo cmake --install $OUT"
        ;;
    windows)
        OUT="$REPO/build/openfpgaloader-windows"
        cmake -S "$SRC" -B "$OUT" -DCMAKE_TOOLCHAIN_FILE="$SRC/cmake/Toolchain-x86_64-w64-mingw32.cmake" \
              -DWINDOWS_CROSSCOMPILE=ON -DCROSS_COMPILE_DEPS=ON -DCMAKE_BUILD_TYPE=Release >"$OUT.cmake.log" 2>&1 \
            || { tail -20 "$OUT.cmake.log"; exit 1; }
        cmake --build "$OUT" --parallel "$(nproc)" >"$OUT.build.log" 2>&1 || { grep -i error "$OUT.build.log" | head -30; exit 1; }
        echo "built: $OUT/openFPGALoader.exe"
        ;;
    *) echo "usage: build.sh [linux|windows]" >&2; exit 2 ;;
esac
