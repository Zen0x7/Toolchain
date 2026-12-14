#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/toolchain-flags.sh"

RE2_VERSION="${RE2_VERSION:-2026-12-08}"
ABSEIL_VERSION="${ABSEIL_VERSION:-20260817.0}"
BUILD_VARIANT="${BUILD_VARIANT:-Release}"
ABSEIL_NO_SANITIZE="${ABSEIL_NO_SANITIZE:-0}"

SHARED=OFF
CMAKE_BUILD_TYPE="$BUILD_VARIANT"
if [ "$SANITIZER" != off ]; then
    SHARED=ON
    CMAKE_BUILD_TYPE=Debug
elif [ "$BUILD_VARIANT" = Debug ]; then
    SHARED=ON
fi

# Abseil y RE2 se instrumentan de verdad. El repo de referencia definía
# SANITIZER_FLAGS pero no los pasaba a CMake y dejaba ambas libs sin instrumentar.
ABSEIL_FLAGS="$SAN_FLAGS"
RE2_FLAGS="$SAN_FLAGS"
if [ "$ABSEIL_NO_SANITIZE" = 1 ]; then
    # El constexpr roto está en los HEADERS de Abseil, así que afecta también a
    # RE2 al incluirlos. Excepción explícita para ambas libs en UBSan.
    echo "WARNING: ABSEIL_NO_SANITIZE=1 -> Abseil y RE2 sin -fsanitize=undefined" >&2
    ABSEIL_FLAGS=$(printf '%s' "$SAN_FLAGS" | sed 's/-fsanitize=undefined//g')
    RE2_FLAGS="$ABSEIL_FLAGS"
fi

cmake_shared_args() {
    local flags="$1"
    CMAKE_EXTRA_ARGS=()
    if [ -n "$flags" ]; then
        CMAKE_EXTRA_ARGS+=(
            -DCMAKE_CXX_FLAGS="$flags"
            -DCMAKE_EXE_LINKER_FLAGS="$flags"
            -DCMAKE_SHARED_LINKER_FLAGS="$flags"
        )
    fi
}

# --- Abseil (dependencia de RE2) ---
git clone --depth 1 --branch "$ABSEIL_VERSION" \
    https://github.com/abseil/abseil-cpp.git /tmp/abseil
cd /tmp/abseil
cmake_shared_args "$ABSEIL_FLAGS"
cmake -S . -B build \
    -DCMAKE_BUILD_TYPE="$CMAKE_BUILD_TYPE" \
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
    -DBUILD_SHARED_LIBS="$SHARED" \
    -DABSL_BUILD_TESTING=OFF \
    -DABSL_USE_GOOGLETEST_HEAD=OFF \
    "${CMAKE_EXTRA_ARGS[@]}"
cmake --build build --target install --parallel 4
cd /
rm -rf /tmp/abseil
ldconfig 2>/dev/null || true

# --- RE2 ---
git clone --depth 1 --branch "$RE2_VERSION" https://github.com/google/re2.git /tmp/re2
cd /tmp/re2
cmake_shared_args "$RE2_FLAGS"
cmake -S . -B build \
    -DCMAKE_BUILD_TYPE="$CMAKE_BUILD_TYPE" \
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
    -DRE2_BUILD_TESTING=OFF \
    -DBUILD_SHARED_LIBS="$SHARED" \
    "${CMAKE_EXTRA_ARGS[@]}"
cmake --build build --target install --parallel 4
cd /
rm -rf /tmp/re2
ldconfig 2>/dev/null || true
