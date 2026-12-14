#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/toolchain-flags.sh"

GTEST_VERSION="${GTEST_VERSION:-v1.18.0}"
BUILD_VARIANT="${BUILD_VARIANT:-Release}"

SHARED=OFF
CMAKE_BUILD_TYPE="$BUILD_VARIANT"
if [ "$SANITIZER" != off ]; then
    SHARED=ON
    CMAKE_BUILD_TYPE=Debug
elif [ "$BUILD_VARIANT" = Debug ]; then
    SHARED=ON
fi

wget -q "https://github.com/google/googletest/archive/refs/tags/$GTEST_VERSION.zip" \
    -O /tmp/googletest.zip
cd /tmp
unzip -q googletest.zip
mv googletest-* googletest
cd googletest

CMAKE_ARGS=(
    -DCMAKE_BUILD_TYPE="$CMAKE_BUILD_TYPE"
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON
    -DBUILD_GMOCK=ON
    -DBUILD_SHARED_LIBS="$SHARED"
    -DINSTALL_GTEST=ON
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
rm -rf /tmp/googletest /tmp/googletest.zip
