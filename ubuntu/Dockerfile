# Ubuntu 26.04 LTS (resolute, glibc). Versión sincronizada con versions.env.
FROM ubuntu:resolute-20261123 AS sysdeps

ENV DEBIAN_FRONTEND=noninteractive \
    BOOST_VERSION=1.93.0 \
    FLATBUFFERS_VERSION=v26.12.11 \
    FMT_VERSION=12.2.1 \
    GTEST_VERSION=v1.18.0 \
    RE2_VERSION=2026-12-08 \
    ABSEIL_VERSION=20260817.0 \
    EDG_VERSION=7.0 \
    SANITIZER=off \
    BUILD_VARIANT=Release

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    clang \
    clang-format \
    clang-tidy \
    ccache \
    cmake \
    ninja-build \
    git \
    wget \
    curl \
    ca-certificates \
    pkg-config \
    zip \
    unzip \
    tzdata \
    libtool \
    automake \
    m4 \
    libssl-dev \
    zlib1g-dev \
    libcurl4-openssl-dev \
    libprotobuf-dev \
    python3 \
    python3-pip \
    perl \
    doxygen \
    graphviz \
    rsync \
    autoconf \
    libnghttp2-dev \
    linux-libc-dev \
    jq \
    shellcheck \
    gdb \
    && rm -rf /var/lib/apt/lists/*

RUN ln -sf /usr/share/zoneinfo/UTC /etc/localtime && echo "UTC" > /etc/timezone

# Hace descubribles libasan/libtsan/libubsan del GCC.
RUN gcc -print-search-dirs | sed -n 's/^libraries: =//p' | tr ':' '\n' \
    > /etc/ld.so.conf.d/gcc.conf && ldconfig

COPY edgcpfe_7.0.tar.gz /tmp/edgcpfe_7.0.tar.gz
COPY scripts/build-edg.sh /tmp/build-edg.sh
COPY versions.env /tmp/versions.env

ENV EDG_BASE=/opt/edg
RUN cd /tmp && bash /tmp/build-edg.sh

COPY scripts /tmp/scripts
RUN cd /tmp && bash /tmp/scripts/install-tools.sh

# --- Capas de dependencias -------------------------------------------------

FROM sysdeps AS deps-release
ENV SANITIZER=off BUILD_VARIANT=Release
RUN cd /tmp && bash /tmp/scripts/build-flatbuffers.sh
RUN cd /tmp && bash /tmp/scripts/build-boost.sh
RUN cd /tmp && bash /tmp/scripts/build-fmt.sh
RUN cd /tmp && bash /tmp/scripts/build-googletest.sh
RUN cd /tmp && bash /tmp/scripts/build-re2.sh
RUN ldconfig

FROM sysdeps AS deps-debug
ENV SANITIZER=off BUILD_VARIANT=Debug
RUN cd /tmp && bash /tmp/scripts/build-flatbuffers.sh
RUN cd /tmp && bash /tmp/scripts/build-boost.sh
RUN cd /tmp && bash /tmp/scripts/build-fmt.sh
RUN cd /tmp && bash /tmp/scripts/build-googletest.sh
RUN cd /tmp && bash /tmp/scripts/build-re2.sh
RUN ldconfig

FROM sysdeps AS deps-asan
ENV SANITIZER=asan BUILD_VARIANT=Debug
RUN cd /tmp && bash /tmp/scripts/build-flatbuffers.sh
RUN cd /tmp && bash /tmp/scripts/build-boost.sh
RUN cd /tmp && bash /tmp/scripts/build-fmt.sh
RUN cd /tmp && bash /tmp/scripts/build-googletest.sh
RUN cd /tmp && bash /tmp/scripts/build-re2.sh
RUN ldconfig

FROM sysdeps AS deps-tsan
ENV SANITIZER=tsan BUILD_VARIANT=Debug
RUN cd /tmp && bash /tmp/scripts/build-flatbuffers.sh
RUN cd /tmp && bash /tmp/scripts/build-boost.sh
RUN cd /tmp && bash /tmp/scripts/build-fmt.sh
RUN cd /tmp && bash /tmp/scripts/build-googletest.sh
RUN cd /tmp && bash /tmp/scripts/build-re2.sh
RUN ldconfig

FROM sysdeps AS deps-ubsan
# Abseil + GCC + UBSan rompe en hash_policy_traits.h (constexpr).
# Excepción explícita: Abseil sin instrumentar; RE2 sí se instrumenta.
ENV SANITIZER=ubsan BUILD_VARIANT=Debug ABSEIL_NO_SANITIZE=1
RUN cd /tmp && bash /tmp/scripts/build-flatbuffers.sh
RUN cd /tmp && bash /tmp/scripts/build-boost.sh
RUN cd /tmp && bash /tmp/scripts/build-fmt.sh
RUN cd /tmp && bash /tmp/scripts/build-googletest.sh
RUN cd /tmp && bash /tmp/scripts/build-re2.sh
RUN ldconfig

# --- Imágenes finales ------------------------------------------------------

FROM deps-release AS final-release
ARG TOOLCHAIN_ARCH=amd64
ENV TOOLCHAIN_NAME=toolchain \
    TOOLCHAIN_VARIANT=release \
    TOOLCHAIN_DISTRO=ubuntu \
    TOOLCHAIN_ARCH=${TOOLCHAIN_ARCH}
COPY toolchain /opt/toolchain
WORKDIR /src

FROM deps-debug AS final-debug
ARG TOOLCHAIN_ARCH=amd64
ENV TOOLCHAIN_NAME=toolchain \
    TOOLCHAIN_VARIANT=debug \
    TOOLCHAIN_DISTRO=ubuntu \
    TOOLCHAIN_ARCH=${TOOLCHAIN_ARCH}
COPY toolchain /opt/toolchain
WORKDIR /src

FROM deps-asan AS final-asan
ARG TOOLCHAIN_ARCH=amd64
ENV TOOLCHAIN_NAME=toolchain \
    TOOLCHAIN_VARIANT=asan \
    TOOLCHAIN_DISTRO=ubuntu \
    TOOLCHAIN_ARCH=${TOOLCHAIN_ARCH} \
    SAN_FLAGS="-fsanitize=address -fno-omit-frame-pointer -g -O1" \
    ASAN_OPTIONS="detect_leaks=0:halt_on_error=1:abort_on_error=1"
COPY toolchain /opt/toolchain
WORKDIR /src

FROM deps-asan AS final-lsan
ARG TOOLCHAIN_ARCH=amd64
ENV TOOLCHAIN_NAME=toolchain \
    TOOLCHAIN_VARIANT=lsan \
    TOOLCHAIN_DISTRO=ubuntu \
    TOOLCHAIN_ARCH=${TOOLCHAIN_ARCH} \
    SAN_FLAGS="-fsanitize=address -fno-omit-frame-pointer -g -O1" \
    ASAN_OPTIONS="detect_leaks=1:halt_on_error=1:abort_on_error=1" \
    LSAN_OPTIONS="print_suppressions=0"
COPY toolchain /opt/toolchain
WORKDIR /src

FROM deps-tsan AS final-tsan
ARG TOOLCHAIN_ARCH=amd64
ENV TOOLCHAIN_NAME=toolchain \
    TOOLCHAIN_VARIANT=tsan \
    TOOLCHAIN_DISTRO=ubuntu \
    TOOLCHAIN_ARCH=${TOOLCHAIN_ARCH} \
    SAN_FLAGS="-fsanitize=thread -fno-omit-frame-pointer -g -O1" \
    TSAN_OPTIONS="halt_on_error=1"
COPY toolchain /opt/toolchain
WORKDIR /src

FROM deps-ubsan AS final-ubsan
ARG TOOLCHAIN_ARCH=amd64
ENV TOOLCHAIN_NAME=toolchain \
    TOOLCHAIN_VARIANT=ubsan \
    TOOLCHAIN_DISTRO=ubuntu \
    TOOLCHAIN_ARCH=${TOOLCHAIN_ARCH} \
    SAN_FLAGS="-fsanitize=undefined -fno-omit-frame-pointer -g -O1" \
    UBSAN_OPTIONS="halt_on_error=1:print_stacktrace=1"
COPY toolchain /opt/toolchain
WORKDIR /src

FROM deps-debug AS final-valgrind
ARG TOOLCHAIN_ARCH=amd64
RUN apt-get update && apt-get install -y --no-install-recommends valgrind \
    && rm -rf /var/lib/apt/lists/*
ENV TOOLCHAIN_NAME=toolchain \
    TOOLCHAIN_VARIANT=valgrind \
    TOOLCHAIN_DISTRO=ubuntu \
    TOOLCHAIN_ARCH=${TOOLCHAIN_ARCH}
COPY toolchain /opt/toolchain
WORKDIR /src
