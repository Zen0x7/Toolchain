# Toolchain

Imágenes base Docker para **compilar y verificar proyectos C++** en varios repos
propios. No es un compilador: empaqueta toolchain, dependencias precompiladas y
herramientas de CI con un **contrato de interfaz estable**. El consumidor elige un
tag y no adivina flags.

- Repo: `https://github.com/Zen0x7/Toolchain`
- Registry: `ghcr.io/zen0x7/toolchain` (minúsculas; GHCR no acepta mayúsculas)
- Arquitecturas: `linux/amd64`, `linux/arm64` (multi-arch real vía manifiesto)
- Diseño y fuentes de versiones: [`PLAN.md`](PLAN.md)

## Matriz

| Distro | Base | release | debug | asan | lsan | tsan | ubsan | valgrind |
|---|---|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| Alpine | `alpine:3.25.0` | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Debian | `debian:trixie-20261123` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Ubuntu | `ubuntu:resolute-20261123` (26.04 LTS) | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |

El release final de tus repos siempre se hace contra `release-alpine`; los
checks de sanitizer corren en Debian/Ubuntu.

### Tags

```
ghcr.io/zen0x7/toolchain:latest-<variant>-<distro>          # multi-arch
ghcr.io/zen0x7/toolchain:latest-<variant>-<distro>-<arch>   # por arquitectura
ghcr.io/zen0x7/toolchain:v<version>-<variant>-<distro>      # versionado
```

Ejemplo: `latest-debug-asan-debian` es el manifiesto que contiene amd64 + arm64.

## Uso desde otro repo

```yaml
jobs:
  test:
    strategy:
      matrix:
        check: [asan, lsan, tsan, ubsan]
        distro: [debian, ubuntu]
        arch: [amd64, arm64]
    runs-on: ${{ matrix.arch == 'amd64' && 'ubuntu-latest' || 'ubuntu-24.04-arm' }}
    container:
      image: ghcr.io/zen0x7/toolchain:latest-${{ matrix.check }}-${{ matrix.distro }}
    steps:
      - uses: actions/checkout@v6
      - run: cmake -S . -B build -DCMAKE_TOOLCHAIN_FILE=/opt/toolchain/toolchain.cmake
      - run: cmake --build build -j2
      - run: ctest --test-dir build --output-on-failure

  release:
    runs-on: ubuntu-latest
    container: ghcr.io/zen0x7/toolchain:latest-release-alpine
    steps:
      - uses: actions/checkout@v6
      - run: cmake -S . -B build -DCMAKE_TOOLCHAIN_FILE=/opt/toolchain/toolchain.cmake
      - run: cmake --build build -j2
      # artefacto estático final
```

## Contrato de la imagen

Cada imagen exporta:

| Variable | Significado |
|---|---|
| `TOOLCHAIN_NAME`, `TOOLCHAIN_VARIANT`, `TOOLCHAIN_DISTRO`, `TOOLCHAIN_ARCH` | identidad de la imagen |
| `SANITIZER`, `SAN_FLAGS` | sanitizer y sus flags |
| `ASAN_OPTIONS` | `detect_leaks=0` en `asan`, `detect_leaks=1` en `lsan` |
| `TSAN_OPTIONS`, `UBSAN_OPTIONS`, `LSAN_OPTIONS` | configuración de cada runtime |
| `CC`, `CXX`, `EDG_BASE` | compilador y EDG |

Además:

- `/opt/toolchain/toolchain.cmake` — pasar con `-DCMAKE_TOOLCHAIN_FILE=...`.
- `/opt/toolchain/env.sh` — `source` para inspeccionar (`toolchain-info`).
- `/usr/local/bin`: `edgcpfe`, `eccp`, `edg_prelink`, `edg_decode`, `edg_munch`,
  `cfe_daemon_client`.

Herramientas incluidas: GCC + Clang, CMake 4.5.1, Ninja 1.13.2, ccache,
clang-format, clang-tidy, gdb, valgrind (glibc), gcovr 8.9, lcov 2.6,
sentry-cli 3.8.4, jq, shellcheck, Doxygen, Graphviz.

Dependencias compiladas desde fuente **con instrumentación completa**: Boost
1.93.0, FlatBuffers v26.12.11, fmt 12.2.1, GoogleTest v1.18.0, RE2 2026-12-08,
Abseil 20260817.0, EDG 7.0.

## Construir localmente

Cada Dockerfile es multi-stage; se elige el target:

```bash
docker build -f debian/Dockerfile --target final-asan \
  --build-arg TOOLCHAIN_ARCH=amd64 \
  -t toolchain:latest-asan-debian-amd64 .

docker build -f alpine/Dockerfile --target final-release \
  -t toolchain:latest-release-alpine-amd64 .
```

## Notas y límites

- **Paralelismo:** los builds internos usan `-j4` en Boost/EDG y `--parallel 4`
  en los builds CMake (Abseil, RE2, FlatBuffers, fmt, GoogleTest).
- **LSan no es un build separado**: vive dentro de la capa ASan. `asan` y `lsan`
  son la misma imagen con distinto `ASAN_OPTIONS`, así que no pagas otro rebuild.
- **Alpine solo publica `release` y `debug`.** musl no provee los runtimes de
  sanitizer (Alpine 3.25 no tiene paquetes `libasan`/`libubsan`, y en arm64 el GCC
  no los incluye), así que asan/lsan/ubsan/tsan/valgrind quedan en glibc.
- **CMake 4.5.1** rechaza `cmake_minimum_required(VERSION < 3.5)`. Si un repo
  consumidor es antiguo, actualízalo o fija CMake 3.31 en ese tag.
- **FlatBuffers 26 / fmt 12** pueden traer cambios de API; validar contra la
  suite de los consumidores tras el upgrade.
- **Abseil + GCC + UBSan** falla en `hash_policy_traits.h` por `constexpr`. La capa
  `deps-ubsan` ya fija `ABSEIL_NO_SANITIZE=1`: Abseil y RE2 quedan sin instrumentar
  **de forma explícita y con warning** (el `constexpr` está en los headers de
  Abseil y RE2 los incluye). Boost, FlatBuffers, fmt y GoogleTest sí se instrumentan.
- **EDG 7.0** es la última versión publicada (ahora open source en edgcpp.org).
  El tarball está vendorizado en `edgcpfe_7.0.tar.gz` y el build lo usa en vez de
  descargarlo de edg.com, que suele estar bloqueado desde CI.
- **clang-format/clang-tidy/ccache** se toman de la distro; Clang 23.1.7 está
  disponible pero aún no se fija vía apt.llvm.org.

## CI

`.github/workflows/ci.yml` construye 3 distros × 7 variantes × 2 arquitecturas
(Excluye `tsan`/`valgrind` en Alpine), usa cache GHA por distro+arch, publica
`--provenance=true`, fusiona los dos arches en un manifiesto y escribe un
`summary` con el estado de toda la matriz. Dependabot revisa las bases los lunes.
