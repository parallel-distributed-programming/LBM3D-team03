#!/bin/bash
# Build lbm3d in release mode into build/. Extra arguments go to cmake, e.g.
#   ./compile.sh -DLBM3D_DOUBLE=ON
#   ./compile.sh -DOpenMP_ROOT=/opt/homebrew/opt/libomp     (macOS, Apple clang + brew libomp)
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
cmake -S "$HERE" -B "$HERE/build" -DCMAKE_BUILD_TYPE=Release "$@"
cmake --build "$HERE/build" -j
