# Toolchain contract para repos consumidores.
#   cmake -S . -B build -DCMAKE_TOOLCHAIN_FILE=/opt/toolchain/toolchain.cmake
# Los flags viven en la imagen (SAN_FLAGS) y no los adivina el consumidor.

set(TOOLCHAIN_NAME "$ENV{TOOLCHAIN_NAME}" CACHE STRING "Toolchain image name")
set(TOOLCHAIN_VARIANT "$ENV{TOOLCHAIN_VARIANT}" CACHE STRING "Build variant")
set(TOOLCHAIN_DISTRO "$ENV{TOOLCHAIN_DISTRO}" CACHE STRING "Base distro")
set(TOOLCHAIN_ARCH "$ENV{TOOLCHAIN_ARCH}" CACHE STRING "Target architecture")
set(TOOLCHAIN_SANITIZER "$ENV{SANITIZER}" CACHE STRING "Sanitizer")

if(NOT DEFINED CMAKE_BUILD_TYPE OR CMAKE_BUILD_TYPE STREQUAL "")
    if(TOOLCHAIN_VARIANT MATCHES "release")
        set(CMAKE_BUILD_TYPE Release CACHE STRING "" FORCE)
    else()
        set(CMAKE_BUILD_TYPE Debug CACHE STRING "" FORCE)
    endif()
endif()

# *_INIT respeta flags que el consumidor pase por línea de comandos.
if(DEFINED ENV{SAN_FLAGS} AND NOT "$ENV{SAN_FLAGS}" STREQUAL "")
    string(STRIP "$ENV{SAN_FLAGS}" TOOLCHAIN_SAN_FLAGS)
    set(CMAKE_C_FLAGS_INIT "${TOOLCHAIN_SAN_FLAGS}")
    set(CMAKE_CXX_FLAGS_INIT "${TOOLCHAIN_SAN_FLAGS}")
    set(CMAKE_EXE_LINKER_FLAGS_INIT "${TOOLCHAIN_SAN_FLAGS}")
    set(CMAKE_SHARED_LINKER_FLAGS_INIT "${TOOLCHAIN_SAN_FLAGS}")
endif()

# Boost se compila estático en TODAS las variantes release; compartido en debug
# y en las variantes con sanitizer. El consumidor no adivina este flag.
if(TOOLCHAIN_VARIANT MATCHES "release")
    set(Boost_USE_STATIC_LIBS ON CACHE BOOL "" FORCE)
    set(Boost_USE_STATIC_RUNTIME ON CACHE BOOL "" FORCE)
else()
    set(Boost_USE_STATIC_LIBS OFF CACHE BOOL "" FORCE)
    set(Boost_USE_STATIC_RUNTIME OFF CACHE BOOL "" FORCE)
endif()

message(STATUS "Toolchain ${TOOLCHAIN_NAME}/${TOOLCHAIN_VARIANT} on ${TOOLCHAIN_DISTRO}/${TOOLCHAIN_ARCH} (sanitizer=${TOOLCHAIN_SANITIZER})")
