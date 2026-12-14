#!/bin/bash
# EDG C/C++ Front End 7.0 (última versión publicada; open source en edgcpp.org).
set -euo pipefail

EDG_VERSION="${EDG_VERSION:-7.0}"
EDG_URL="${EDG_URL:-https://www.edg.com/edgcpfe_${EDG_VERSION}.tar.gz}"
EDG_PREFIX="${EDG_PREFIX:-/opt/edg}"
BIN_DIR="${BIN_DIR:-/usr/local/bin}"
CXX="${CXX:-g++}"
CC="${CC:-gcc}"
JOBS="${JOBS:-4}"

GXX_PATH=$(command -v "$CXX")
GCC_PATH=$(command -v "$CC")

GCC_VERSION=$("$GXX_PATH" -dumpfullversion 2>/dev/null || "$GXX_PATH" -dumpversion)
IFS=. read -r GCC_MAJOR GCC_MINOR GCC_PATCH <<< "$GCC_VERSION"
GCC_MAJOR="${GCC_MAJOR:-0}"
GCC_MINOR="${GCC_MINOR:-0}"
GCC_PATCH="${GCC_PATCH:-0}"
GNU_VERSION=$(printf '%d%02d%02d' "$GCC_MAJOR" "$GCC_MINOR" "$GCC_PATCH")

GNU_TARGET=$("$GXX_PATH" -dumpmachine 2>/dev/null || true)
EXTRA_CXXFLAGS=""
EXTRA_C_TO_OBJ_OPTIONS=""
case "$GNU_TARGET" in
    *musl*)
        EXTRA_CXXFLAGS="$EXTRA_CXXFLAGS -D__isnan=__builtin_isnan -D__finite=__builtin_isfinite"
        ;;
esac
case "$GNU_TARGET" in
    aarch64*)
        EXTRA_CXXFLAGS="$EXTRA_CXXFLAGS -D__float128=_Float128"
        EXTRA_C_TO_OBJ_OPTIONS="-D__float128=_Float128"
        ;;
esac

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

# El tarball puede venir incluido en el repo: edg.com suele estar bloqueado
# desde runners de CI. Si existe local, no se descarga nada.
EDG_TARBALL="${EDG_TARBALL:-}"
if [ -z "$EDG_TARBALL" ]; then
    for candidate in /tmp/edgcpfe_7.0.tar.gz /tmp/edgcpfe.tar.gz; do
        if [ -f "$candidate" ]; then
            EDG_TARBALL="$candidate"
            break
        fi
    done
fi

if [ -n "$EDG_TARBALL" ]; then
    echo "Using local EDG tarball: $EDG_TARBALL"
    cp "$EDG_TARBALL" "$TMP_DIR/edgcpfe.tar.gz"
elif command -v curl >/dev/null 2>&1; then
    curl -fsSL "$EDG_URL" -o "$TMP_DIR/edgcpfe.tar.gz"
else
    wget -q "$EDG_URL" -O "$TMP_DIR/edgcpfe.tar.gz"
fi

mkdir -p "$TMP_DIR/src"
tar -xzf "$TMP_DIR/edgcpfe.tar.gz" -C "$TMP_DIR/src"
EDG_SRC=$(find "$TMP_DIR/src" -mindepth 1 -maxdepth 1 -type d -name 'release_*' | head -n 1)

cd "$EDG_SRC"
cp src/defines.h.linux src/defines.h
cp sample_edg_eccp_config/edg_eccp_config.linux edg_eccp_config
chmod u+w edg_eccp_config

(
    cd lib
    ../sample_edg_eccp_config/make_g++_incl_paths
    ../misc/make_predef_macro_table --gcc "$GCC_PATH" --g++ "$GXX_PATH"
)

{
    echo "GNU_VERSION=$GNU_VERSION"
    if [ -n "$EXTRA_C_TO_OBJ_OPTIONS" ]; then
        printf 'EDG_C_TO_OBJ_DEFAULT_OPTIONS="$EDG_C_TO_OBJ_DEFAULT_OPTIONS %s"\n' "$EXTRA_C_TO_OBJ_OPTIONS"
    fi
    cat <<'EOF'
export EDG_LIB_ECCP_FLAGS="--g++ --gnu_version=$GNU_VERSION"
export EDG_CPFE_DEFAULT_OPTIONS="${EDG_CPFE_DEFAULT_OPTIONS:-} --g++ --gnu_version=$GNU_VERSION"
EOF
} >> edg_eccp_config

export EDG_BASE="$PWD"
make -j"$JOBS" \
    CXX="$GXX_PATH" \
    LDFLAGS="-std=c++14" \
    CXXFLAGS="-std=c++14 -x c++ -DIL_SHOULD_BE_WRITTEN_TO_FILE $EXTRA_CXXFLAGS"

cat <<'EOF' >> edg_eccp_config
EDG_DEFAULT_INCLUDE_DIRS="$gpp_incl_paths:$EDG_BASE/include"
EDG_INCLDIR="$EDG_DEFAULT_INCLUDE_DIRS"
EDG_CINCLDIR="$EDG_DEFAULT_INCLUDE_DIRS:$EDG_GCC_DIR/include"
EOF

install -d "$EDG_PREFIX"
cp -a bin include lib edg_eccp_config "$EDG_PREFIX/"
chmod 0444 "$EDG_PREFIX/edg_eccp_config"

install -d "$BIN_DIR"
for file in "$EDG_PREFIX"/bin/* "$EDG_PREFIX"/lib/edg_prelink "$EDG_PREFIX"/lib/edg_decode "$EDG_PREFIX"/lib/edg_munch "$EDG_PREFIX"/lib/cfe_daemon_client; do
    [ -e "$file" ] || continue
    ln -sf "$file" "$BIN_DIR/$(basename "$file")"
done

cd /
rm -rf "$TMP_DIR"
trap - EXIT
