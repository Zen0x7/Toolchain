#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/toolchain-flags.sh"

FMT_VERSION="${FMT_VERSION:-12.2.1}"
BUILD_VARIANT="${BUILD_VARIANT:-Release}"

SHARED=OFF
CMAKE_BUILD_TYPE="$BUILD_VARIANT"
if [ "$SANITIZER" != off ]; then
    SHARED=ON
    CMAKE_BUILD_TYPE=Debug
elif [ "$BUILD_VARIANT" = Debug ]; then
    SHARED=ON
fi

git clone --depth 1 --branch "$FMT_VERSION" https://github.com/fmtlib/fmt.git /tmp/fmt
cd /tmp/fmt

CMAKE_ARGS=(
    -DCMAKE_BUILD_TYPE="$CMAKE_BUILD_TYPE"
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON
    -DFMT_TEST=OFF
    -DFMT_DOC=OFF
    -DBUILD_SHARED_LIBS="$SHARED"
)
if [ -n "$SAN_FLAGS" ]; then
    CMAKE_ARGS+=(
        -DCMAKE_CXX_FLAGS="$SAN_FLAGS"
        -DCMAKE_EXE_LINKER_FLAGS="$SAN_FLAGS"
        -DCMAKE_SHARED_LINKER_FLAGS="$SAN_FLAGS"
    )
fi

cmake -S . -B build "${CMAKE_ARGS[@]}"
cmake --build build --target install --parallel 2
cd /
rm -rf /tmp/fmt
