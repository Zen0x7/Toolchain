#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/toolchain-flags.sh"

BOOST_VERSION="${BOOST_VERSION:-1.93.0}"
BUILD_VARIANT="${BUILD_VARIANT:-Release}"
BOOST_LIBS="--with-json --with-program_options --with-charconv"
BOOST_VERSION_DASH="${BOOST_VERSION//./_}"
BOOST_URL="https://archives.boost.io/release/$BOOST_VERSION/source/boost_$BOOST_VERSION_DASH.tar.gz"

cd /tmp

# Boost.Build ignora CC/CXX: anteponemos el directorio del compilador al PATH.
if [ -n "${CXX:-}" ]; then
    CXX_DIR="$(dirname "$CXX" 2>/dev/null)"
    if [ "$CXX_DIR" != "." ] && [ -d "$CXX_DIR" ] && [[ ":$PATH:" != *":$CXX_DIR:"* ]]; then
        export PATH="$CXX_DIR:$PATH"
    fi
fi

wget -q "$BOOST_URL"
tar -xf "boost_$BOOST_VERSION_DASH.tar.gz"
if [ -d "boost_$BOOST_VERSION_DASH" ]; then
    BOOST_DIR="boost_$BOOST_VERSION_DASH"
else
    BOOST_DIR=$(ls -d boost_*/)
fi
cd "$BOOST_DIR"
sh bootstrap.sh

# shellcheck disable=SC2086
if [ "$SANITIZER" != off ]; then
    ./b2 install \
        $BOOST_LIBS \
        variant=release debug-symbols=on link=shared runtime-link=shared \
        cxxflags="$SAN_CXX_FLAGS" \
        linkflags="$SAN_LINK_FLAGS" \
        -j4
elif [ "$BUILD_VARIANT" = Debug ]; then
    ./b2 install \
        $BOOST_LIBS \
        variant=debug debug-symbols=on link=shared runtime-link=shared \
        -j4
else
    # b2 compila link=static sin PIC por defecto; el flag explícito es necesario.
    ./b2 install \
        $BOOST_LIBS \
        variant=release debug-symbols=off link=static runtime-link=static optimization=speed \
        cxxflags=-fPIC \
        -j4
fi

cd ..
rm -rf "$BOOST_DIR" "boost_$BOOST_VERSION_DASH.tar.gz"
