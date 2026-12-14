# Alpine 3.25.0 — musl, enlazado estático. Versión sincronizada con versions.env.
FROM alpine:3.25.0 AS sysdeps

ENV BOOST_VERSION=1.93.0 \
    FLATBUFFERS_VERSION=v26.12.11 \
    FMT_VERSION=12.2.1 \
    GTEST_VERSION=v1.18.0 \
    RE2_VERSION=2026-12-08 \
    ABSEIL_VERSION=20260817.0 \
    EDG_VERSION=7.0 \
    SANITIZER=off \
    BUILD_VARIANT=Release

RUN apk update && apk add --no-cache \
    alpine-sdk \
    clang \
    clang-extra-tools \
    libasan \
    libubsan \
    ccache \
    cmake \
    ninja \
    git \
    wget \
    curl \
    bash \
    zip \
    unzip \
    tzdata \
    libtool \
    automake \
    m4 \
    re2c \
    supervisor \
    openssl-dev \
    openssl-libs-static \
    zlib-dev \
    zlib-static \
    zstd-static \
    libcurl \
    curl-dev \
    curl-static \
    protobuf-dev \
    python3 \
    py3-pip \
    perl \
    doxygen \
    graphviz \
    rsync \
    gcovr \
    lcov \
    autoconf \
    nghttp2-dev \
    nghttp2-static \
    brotli-static \
    libidn2-static \
    libpsl-static \
    libunistring-static \
    linux-headers \
    coreutils \
    ca-certificates \
    jq \
    shellcheck \
    gdb \
    elfutils \
    binutils

RUN ln -sf /usr/share/zoneinfo/UTC /etc/localtime && echo "UTC" > /etc/timezone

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

FROM sysdeps AS deps-debug
ENV SANITIZER=off BUILD_VARIANT=Debug
RUN cd /tmp && bash /tmp/scripts/build-flatbuffers.sh
RUN cd /tmp && bash /tmp/scripts/build-boost.sh
RUN cd /tmp && bash /tmp/scripts/build-fmt.sh
RUN cd /tmp && bash /tmp/scripts/build-googletest.sh
RUN cd /tmp && bash /tmp/scripts/build-re2.sh

FROM sysdeps AS deps-asan
ENV SANITIZER=asan BUILD_VARIANT=Debug
RUN cd /tmp && bash /tmp/scripts/build-flatbuffers.sh
RUN cd /tmp && bash /tmp/scripts/build-boost.sh
RUN cd /tmp && bash /tmp/scripts/build-fmt.sh
RUN cd /tmp && bash /tmp/scripts/build-googletest.sh
RUN cd /tmp && bash /tmp/scripts/build-re2.sh

FROM sysdeps AS deps-ubsan
ENV SANITIZER=ubsan BUILD_VARIANT=Debug
RUN cd /tmp && bash /tmp/scripts/build-flatbuffers.sh
RUN cd /tmp && bash /tmp/scripts/build-boost.sh
RUN cd /tmp && bash /tmp/scripts/build-fmt.sh
RUN cd /tmp && bash /tmp/scripts/build-googletest.sh
RUN cd /tmp && bash /tmp/scripts/build-re2.sh

# --- Imágenes finales ------------------------------------------------------
# Alpine no publica tsan ni valgrind (musl).

FROM deps-release AS final-release
ARG TOOLCHAIN_ARCH=amd64
ENV TOOLCHAIN_NAME=toolchain \
    TOOLCHAIN_VARIANT=release \
    TOOLCHAIN_DISTRO=alpine \
    TOOLCHAIN_ARCH=${TOOLCHAIN_ARCH}
COPY toolchain /opt/toolchain
WORKDIR /src

FROM deps-debug AS final-debug
ARG TOOLCHAIN_ARCH=amd64
ENV TOOLCHAIN_NAME=toolchain \
    TOOLCHAIN_VARIANT=debug \
    TOOLCHAIN_DISTRO=alpine \
    TOOLCHAIN_ARCH=${TOOLCHAIN_ARCH}
COPY toolchain /opt/toolchain
WORKDIR /src

FROM deps-asan AS final-asan
ARG TOOLCHAIN_ARCH=amd64
ENV TOOLCHAIN_NAME=toolchain \
    TOOLCHAIN_VARIANT=asan \
    TOOLCHAIN_DISTRO=alpine \
    TOOLCHAIN_ARCH=${TOOLCHAIN_ARCH} \
    SAN_FLAGS="-fsanitize=address -fno-omit-frame-pointer -g -O1" \
    ASAN_OPTIONS="detect_leaks=0:halt_on_error=1:abort_on_error=1"
COPY toolchain /opt/toolchain
WORKDIR /src

FROM deps-asan AS final-lsan
ARG TOOLCHAIN_ARCH=amd64
ENV TOOLCHAIN_NAME=toolchain \
    TOOLCHAIN_VARIANT=lsan \
    TOOLCHAIN_DISTRO=alpine \
    TOOLCHAIN_ARCH=${TOOLCHAIN_ARCH} \
    SAN_FLAGS="-fsanitize=address -fno-omit-frame-pointer -g -O1" \
    ASAN_OPTIONS="detect_leaks=1:halt_on_error=1:abort_on_error=1" \
    LSAN_OPTIONS="print_suppressions=0"
COPY toolchain /opt/toolchain
WORKDIR /src

FROM deps-ubsan AS final-ubsan
ARG TOOLCHAIN_ARCH=amd64
ENV TOOLCHAIN_NAME=toolchain \
    TOOLCHAIN_VARIANT=ubsan \
    TOOLCHAIN_DISTRO=alpine \
    TOOLCHAIN_ARCH=${TOOLCHAIN_ARCH} \
    SAN_FLAGS="-fsanitize=undefined -fno-omit-frame-pointer -g -O1" \
    UBSAN_OPTIONS="halt_on_error=1:print_stacktrace=1"
COPY toolchain /opt/toolchain
WORKDIR /src
