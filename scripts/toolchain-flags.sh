#!/bin/bash
# Única fuente de verdad de los flags de sanitizer.
# Todos los scripts de build hacen source de este archivo.
set -euo pipefail

SANITIZER="${SANITIZER:-off}"

case "$SANITIZER" in
    asan)  SAN_FLAGS="-fsanitize=address -fno-omit-frame-pointer -g -O1" ;;
    tsan)  SAN_FLAGS="-fsanitize=thread -fno-omit-frame-pointer -g -O1" ;;
    ubsan) SAN_FLAGS="-fsanitize=undefined -fno-omit-frame-pointer -g -O1" ;;
    off|"") SAN_FLAGS="" ;;
    *) echo "Unknown sanitizer: $SANITIZER" >&2; exit 1 ;;
esac

SAN_CXX_FLAGS="$SAN_FLAGS"
SAN_LINK_FLAGS="$SAN_FLAGS"

export SANITIZER SAN_FLAGS SAN_CXX_FLAGS SAN_LINK_FLAGS
