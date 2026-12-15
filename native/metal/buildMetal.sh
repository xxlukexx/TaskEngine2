#!/bin/sh
set -eu
cd "$(dirname "$0")"
flags=
case "${1:-}" in
    profile) flags=-DTE_GAZE_PROFILE ;;
    test-growth) flags=-DTE_METAL_GROWTH_TEST ;;
    "") ;;
    *) echo "Usage: sh buildMetal.sh [profile|test-growth]" >&2; exit 1 ;;
esac
xcrun clang++ -std=c++17 -Wall -Wno-deprecated-declarations -O2 -fobjc-arc \
    $flags -framework Metal -framework MetalKit -framework Cocoa -framework QuartzCore \
    -framework CoreGraphics -framework CoreVideo teMetalHost.mm -o teMetalHost
"${MATLAB_ROOT:-/Applications/MATLAB_R2026a.app}/bin/mex" -R2018a \
    CXXFLAGS="\$CXXFLAGS -std=c++17 $flags" LDFLAGS='$LDFLAGS -framework OpenGL' teMetal.cpp
