# Plan detallado — Zen0x7/Toolchain

Repo de imágenes base Docker para compilar y verificar proyectos C++ en múltiples
repositorios propios. No es un compilador: es una **toolchain empaquetada** con un
contrato de interfaz estable, para que un repo consumidor solo elija un tag.

- GitHub: `https://github.com/Zen0x7/Toolchain.git`
- Registry: `ghcr.io/zen0x7/toolchain` (GHCR exige minúsculas; el repo se llama `Toolchain`)
- Arquitecturas: **amd64** (`ubuntu-latest`) y **arm64** (`ubuntu-24.04-arm`)
- Estado: **plan → implementación**. Versiones consultadas el **2026-12-14**.

---

## 1. Objetivo y principio rector

Tres capas de instrumentación (`off`, `asan`, `tsan`, `ubsan`) y cuatro señales de
calidad independientes:

| Señal | Tag | Qué detecta |
|---|---|---|
| ASAN | `debug-asan` | UAF, OOB, double-free, etc. (`detect_leaks=0`) |
| LSAN | `debug-lsan` | lo anterior **+ fugas** (`detect_leaks=1`) |
| TSAN | `debug-tsan` | data races |
| UBSAN | `debug-ubsan` | comportamiento indefinido |

Más `debug-valgrind` en glibc. El release final de los repos consumidores se hace
contra **Alpine estático**.

**Principio:** una señal = un tag; un tag = un contrato de ENV conocido. El
consumidor nunca adivina flags.

---

## 2. Bases y arquitecturas

| Distro | Tag base (verificado 2026-12-14) | amd64 | arm64 |
|---|---|:---:|:---:|
| Alpine | `alpine:3.25.0` | ✅ | ✅ |
| Debian | `debian:trixie-20261123` | ✅ | ✅ |
| Ubuntu | `ubuntu:resolute-20261123` (26.04 LTS) | ✅ | ✅ |

**BusyBox no puede ser base de build.** Es un multi-call binary de userspace: no
es compilador, no es libc de desarrollo, no trae headers ni `make`/`cmake`.
`busybox:musl` ya es Alpine por debajo; `busybox:glibc` arrastra la glibc de una
Debian concreta, con riesgo de `GLIBC_2.xx not found`. BusyBox queda para el
futuro como runtime mínimo de smoke-test del binario final, derivado de la misma
distro para evitar skew de glibc.

### Soporte por variante

| Variante | amd64 / arm64 glibc | Alpine (musl) |
|---|:---:|:---:|
| `release` | ✅ | ✅ |
| `debug` | ✅ | ✅ |
| `asan` | ✅ | ❌ |
| `lsan` | ✅ | ❌ |
| `ubsan` | ✅ | ❌ |
| `tsan` | ✅ | ❌ |
| `valgrind` | ✅ | ❌ |

`riscv64` quedó diferido por decisión propia para enfocarse en la base; la
investigación (TSan no soportado, Valgrind sin port, ASan/LSan best-effort bajo
QEMU, EDG a validar) se conserva en el apéndice §9.

---

## 3. Decisión de LSAN

LSan se obtiene **dentro de la capa ASan**, no con `-fsanitize=leak` standalone:
el modo standalone trae interceptors propios, más reducidos y menos probados, con
falsos positivos/negativos en C++, además de no combinar con ASan/TSan/Valgrind.

| Tag | `ASAN_OPTIONS` | Señal |
|---|---|---|
| `debug-asan` | `detect_leaks=0` | errores de memoria |
| `debug-lsan` | `detect_leaks=1:halt_on_error=1` | errores de memoria + fugas |

`lsan` reutiliza la capa `deps-asan`: no hay rebuild extra.

---

## 4. Estructura

```
Toolchain/
├── PLAN.md
├── README.md
├── versions.env                   # única fuente de verdad de versiones
├── alpine/Dockerfile
├── debian/Dockerfile
├── ubuntu/Dockerfile
├── scripts/
│   ├── toolchain-flags.sh
│   ├── build-boost.sh
│   ├── build-flatbuffers.sh
│   ├── build-fmt.sh
│   ├── build-googletest.sh
│   ├── build-re2.sh               # Abseil + RE2 instrumentados
│   ├── build-edg.sh
│   └── install-tools.sh
├── toolchain/
│   ├── toolchain.cmake
│   └── env.sh
├── .github/workflows/ci.yml
├── .github/dependabot.yml
└── .dockerignore
```

### Dockerfile por capas

Cada distro define los targets:

```
sysdeps → deps-release, deps-debug, deps-asan, deps-tsan, deps-ubsan
        → final-release, final-debug, final-asan, final-lsan,
          final-tsan, final-ubsan, final-valgrind
```

Alpine solo define `deps-release`, `deps-debug` y sus finales correspondientes:
musl no tiene runtimes de sanitizer (ni paquetes `libasan`/`libubsan` en 3.25). CI construye con `--target`.

---

## 5. Versiones (vetadas 2026-12-14)

| Componente | Antes | **Ahora** |
|---|---|---|
| Alpine | 3.24.3 | **3.25.0** |
| Debian | trixie-20261020 | **trixie-20261123** |
| Ubuntu | noble-20260930.1 | **resolute-20261123** (26.04 LTS) |
| Boost | 1.92.0 | **1.93.0** |
| FlatBuffers | v23.5.26 | **v26.12.11** |
| fmt | 11.0.2 | **12.2.1** |
| GoogleTest | commit `03597a01` | **v1.18.0** |
| RE2 | 2025-11-05 | **2026-12-08** |
| Abseil | 20250127.2 | **20260817.0** |
| EDG | 7.0 | **7.0** (fijo: no hay versión nueva) |
| CMake | distro | **4.5.1** |
| Ninja | distro | **1.13.2** |
| ccache | distro | **4.14.4** |
| Clang | distro | 23.1.7 disponible; se usa el de la distro en la base |
| gcovr | distro | **8.9** |
| lcov | distro | **v2.6** |
| sentry-cli | — | **3.8.4** |

Riesgos documentados: CMake 4.x rechaza `cmake_minimum_required < 3.5`;
FlatBuffers 26 y fmt 12 pueden cambiar API; EDG 7.0 es la última versión
publicada y ahora es open source en edgcpp.org.

### Instrumentación profunda

`scripts/toolchain-flags.sh` es la única fuente de verdade de flags:

```bash
case "${SANITIZER:-off}" in
  asan)  SAN_FLAGS="-fsanitize=address -fno-omit-frame-pointer -g -O1" ;;
  tsan)  SAN_FLAGS="-fsanitize=thread -fno-omit-frame-pointer -g -O1" ;;
  ubsan) SAN_FLAGS="-fsanitize=undefined -fno-omit-frame-pointer -g -O1" ;;
  *)     SAN_FLAGS="" ;;
esac
```

Todos los scripts lo hacen `source`. Boost recibe `cxxflags`/`linkflags`; los
scripts CMake reciben `CMAKE_CXX_FLAGS`, `CMAKE_EXE_LINKER_FLAGS` y
`CMAKE_SHARED_LINKER_FLAGS`. El repo de referencia no instrumentaba RE2/Abseil;
aquí sí. Si Abseil + GCC + UBSan falla (`hash_policy_traits.h`, `constexpr`), se
permite `ABSEIL_NO_SANITIZE=1` como excepción **explícita y documentada**, nunca
silenciosa.

---

## 6. Contrato de interfaz

Cada imagen expone:

```bash
TOOLCHAIN_NAME=toolchain
TOOLCHAIN_VARIANT=asan
TOOLCHAIN_DISTRO=debian
TOOLCHAIN_ARCH=amd64
SANITIZER=asan
SAN_FLAGS=...
CC=... CXX=...
ASAN_OPTIONS=detect_leaks=0:halt_on_error=1:abort_on_error=1
TSAN_OPTIONS=halt_on_error=1
UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1
LSAN_OPTIONS=print_suppressions=0
```

En `debug-lsan`: `ASAN_OPTIONS=detect_leaks=1:halt_on_error=1`.

Además: `/opt/toolchain/toolchain.cmake`, `/opt/toolchain/env.sh`, y los binarios
EDG (`edgcpfe`, `eccp`, `edg_prelink`, `edg_decode`, `edg_munch`,
`cfe_daemon_client`) en `/usr/local/bin` con `EDG_BASE=/opt/edg`.

Herramientas: clang-format, clang-tidy, ninja, ccache, gcovr, lcov, sentry-cli,
gdb, valgrind (glibc), pkg-config, jq, shellcheck, cmake, git, curl, wget,
zip/unzip, python3, doxygen, graphviz, autotools, protobuf, openssl, zlib, zstd,
libcurl, nghttp2, brotli, ca-certificates.

Uso desde un repo consumidor:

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
```

---

## 7. Tags y CI

```
latest-<variant>-<distro>-<arch>       # amd64 | arm64
v<semver>-<variant>-<distro>-<arch>
```

El job `manifest` fusiona ambos arches con `buildx imagetools create` en:

```
latest-<variant>-<distro>
v<semver>-<variant>-<distro>
```

Workflow:

- Triggers: push `master`, tags `v*`, cron diario `06:00 UTC`, `workflow_dispatch`,
  PRs (build sin push).
- Matrix: `distro × variant × arch`, `exclude` de `tsan`/`valgrind` en Alpine.
- Cache GHA `type=gha,scope=<distro>-<arch>-<capa>`, `--provenance=true`.
- Job `summary` con `if: always()` escribe la tabla a `$GITHUB_STEP_SUMMARY` y
  falla si algún check falló: el badge único de tus repos.
- Dependabot docker semanal lunes para `/`, `/alpine`, `/debian`, `/ubuntu`.

Coste: 5 capas × 3 distros × 2 arches = **30 builds completos** + 10 tags
delgados (`lsan` y `valgrind`).

---

## 8. Fases

1. **Fase 0** — `git init`, remote, este plan, `versions.env`, README.
2. **Fase 1** — scripts y 3 Dockerfiles por capas.
3. **Fase 2** — CI multi-arch, manifiestos, `summary`, dependabot.
4. **Fase 3** — workflow reutilizable para repos consumidores.
5. **Fase 4 (opcional)** — runtime mínimo BusyBox derivado de la misma distro.
6. **Fase 5 (diferido)** — riscv64; ver apéndice.

---

## 9. Apéndice: investigación riscv64 (diferido)

Verificado en Docker Hub: `alpine:3.25.0`, `debian:trixie-20261123` y
`ubuntu:resolute-20261123` publican `linux/riscv64`. No hacía falta imagen custom.

- **TSan no soportado**: la doc oficial lista en Linux solo `aarch64`, `x86_64`,
  `powerpc64`, `powerpc64le`; otros arches requieren contribuciones. Tampoco es
  fiable bajo QEMU.
- **Valgrind**: sin port riscv64 upstream.
- **ASan/LSan**: compiler-rt tiene soporte, pero best-effort bajo emulación.
- **UBSan**: runtime portable, factible.
- **EDG**: `build-edg.sh` compila desde fuente; plausible, pero requiere smoke-build.
- GitHub no ofrece runners riscv64: habría que usar self-hosted o
  `docker/setup-qemu-action@v3` (mucho más lento).

Fuentes: Docker Hub API (`library/alpine`, `library/debian`, `library/ubuntu`);
GitHub API de releases/tags de todos los componentes; documentación de
ThreadSanitizer/AddressSanitizer/UndefinedBehaviorSanitizer/LeakSanitizer de
clang.llvm.org; edg.com.
