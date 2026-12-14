#!/bin/bash
# Contrato de la imagen. Se puede hacer source para inspeccionarlo o reutilizarlo.
set -euo pipefail

export CC="${CC:-gcc}"
export CXX="${CXX:-g++}"

toolchain-info() {
    cat <<EOF
toolchain:      ${TOOLCHAIN_NAME:-toolchain}
variant:        ${TOOLCHAIN_VARIANT:-unknown}
distro:         ${TOOLCHAIN_DISTRO:-unknown}
arch:           ${TOOLCHAIN_ARCH:-unknown}
sanitizer:      ${SANITIZER:-off}
sanitizer flags:${SAN_FLAGS:- (none)}
CC:             $CC
CXX:            $CXX
ASAN_OPTIONS:   ${ASAN_OPTIONS:-}
TSAN_OPTIONS:   ${TSAN_OPTIONS:-}
UBSAN_OPTIONS:  ${UBSAN_OPTIONS:-}
LSAN_OPTIONS:   ${LSAN_OPTIONS:-}
EDG_BASE:       ${EDG_BASE:-}
cmake file:     /opt/toolchain/toolchain.cmake
EOF
}
