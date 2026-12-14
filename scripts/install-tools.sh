#!/bin/bash
# Herramientas de CI con versión fijada.
# En musl se usan los binarios de apk: los releases oficiales de CMake/Ninja
# para Linux están enlazados contra glibc y no corren en Alpine.
set -euo pipefail

source "$(dirname "$0")/../versions.env"

ARCH=$(uname -m)
case "$ARCH" in
    x86_64)  SENTRY_ARCH=x86_64 ;;
    aarch64) SENTRY_ARCH=aarch64 ;;
    *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;;
esac

# sentry-cli es un binario Go estático: funciona en glibc y en musl.
curl -fsSL \
    "https://github.com/getsentry/sentry-cli/releases/download/$SENTRY_CLI_VERSION/sentry-cli-Linux-$SENTRY_ARCH" \
    -o /usr/local/bin/sentry-cli
chmod 0755 /usr/local/bin/sentry-cli

# gcovr desde PyPI con versión fijada.
pip3 install --break-system-packages --no-cache-dir "gcovr==$GCOVR_VERSION"

# lcov desde el release oficial (Perl, portable).
wget -q "https://github.com/linux-test-project/lcov/archive/refs/tags/$LCOV_VERSION.tar.gz" \
    -O /tmp/lcov.tar.gz
tar -xzf /tmp/lcov.tar.gz -C /tmp
cd /tmp/lcov-*/
# El tarball no trae .git, así que get_version.sh caería en 2.5.0-beta.
printf 'VERSION=%s\nRELEASE=1\n' "${LCOV_VERSION#v}" > .version
# LCOV_NO_DOC evita sphinx-build y LCOV_NO_XS evita compilar la extensión XS
# (que necesita headers de desarrollo de Perl).
make LCOV_NO_DOC=1 LCOV_NO_XS=1 install
cd /
rm -rf /tmp/lcov.tar.gz /tmp/lcov-*

if command -v apk >/dev/null 2>&1; then
    echo "musl: cmake/ninja/ccache/clang-format/clang-tidy desde apk"
    exit 0
fi

# CMake y Ninja oficiales en glibc.
case "$ARCH" in
    x86_64)  NINJA_ASSET=ninja-linux.zip ;;
    aarch64) NINJA_ASSET=ninja-linux-aarch64.zip ;;
esac

install -d /opt/cmake
curl -fsSL \
    "https://github.com/Kitware/CMake/releases/download/v$CMAKE_VERSION/cmake-$CMAKE_VERSION-linux-$ARCH.tar.gz" \
    | tar -xz -C /opt/cmake --strip-components=1
for tool in cmake ctest cpack; do
    ln -sf "/opt/cmake/bin/$tool" "/usr/local/bin/$tool"
done

curl -fsSL "https://github.com/ninja-build/ninja/releases/download/$NINJA_VERSION/$NINJA_ASSET" \
    -o /tmp/ninja.zip
unzip -q -o /tmp/ninja.zip -d /usr/local/bin ninja
chmod 0755 /usr/local/bin/ninja
rm -f /tmp/ninja.zip

echo "ccache/clang-format/clang-tidy: versiones de la distro (documentado en README)"
