#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/toolchain-flags.sh"

FLATBUFFERS_VERSION="${FLATBUFFERS_VERSION:-v26.12.11}"
BUILD_VARIANT="${BUILD_VARIANT:-Release}"

SHARED=OFF
CMAKE_BUILD_TYPE="$BUILD_VARIANT"
if [ "$SANITIZER" != off ]; then
    SHARED=ON
    CMAKE_BUILD_TYPE=Debug
elif [ "$BUILD_VARIANT" = Debug ]; then
    SHARED=ON
fi

git clone --depth 1 --branch "$FLATBUFFERS_VERSION" \
    https://github.com/google/flatbuffers.git /tmp/flatbuffers
cd /tmp/flatbuffers

CMAKE_ARGS=(
    -DCMAKE_BUILD_TYPE="$CMAKE_BUILD_TYPE"
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON
    -DFLATBUFFERS_BUILD_TESTS=OFF
    -DFLATBUFFERS_BUILD_SHAREDLIB="$SHARED"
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
rm -rf /tmp/flatbuffers
