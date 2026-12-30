cmake_minimum_required(VERSION 3.20)
project(xila_native_application LANGUAGES C)

if(NOT XILA_SDK_ROOT)
  message(FATAL_ERROR "Configure with the Xila SDK's xila-toolchain.cmake.")
endif()
if(NOT XILA_APP_NAME)
  set(XILA_APP_NAME hello)
endif()

# The same instructions and float ABI as the SDK libraries.
if(XILA_TARGET_FLAG MATCHES "x86_64")
  set(ZIG_TARGET -target x86_64-freestanding-none)
elseif(XILA_TARGET_FLAG MATCHES "thumbv7em")
  set(ZIG_TARGET -target thumb-freestanding-eabihf -mcpu=cortex_m4+vfp4d16sp)
elseif(XILA_TARGET_FLAG MATCHES "riscv32")
  set(ZIG_TARGET -target riscv32-freestanding-none -mcpu=generic_rv32+m+a+c)
else()
  message(FATAL_ERROR "Unsupported SDK target: ${XILA_TARGET_FLAG}")
endif()

# Zig compiles one object and the linker of the SDK links it. The object feeds both outputs:
# the loadable static-PIE ELF below and the statically linked archive that
# `mise run build:linked` packs with Core's link-archive.
set(ZIG_CACHE --cache-dir "${CMAKE_BINARY_DIR}/zig-cache")
file(GLOB_RECURSE XILA_APP_SOURCES CONFIGURE_DEPENDS src/*.zig)
add_custom_command(
  OUTPUT xila.zig
  COMMAND zig translate-c ${ZIG_TARGET} ${ZIG_CACHE} -I "${XILA_SDK_ROOT}/include/posix"
          -I "${XILA_SDK_ROOT}/include" "${XILA_SDK_ROOT}/include/xila/graphics.h" > xila.zig.new
  COMMAND "${CMAKE_COMMAND}" -E rename xila.zig.new xila.zig
  DEPENDS "${XILA_SDK_ROOT}/include/xila/graphics.h"
  VERBATIM)
add_custom_command(
  OUTPUT "${XILA_APP_NAME}.o"
  COMMAND zig build-obj ${ZIG_TARGET} ${ZIG_CACHE} -O ReleaseSmall -fPIC -fstrip -fno-unwind-tables
          --dep xila
          "-Mroot=${CMAKE_CURRENT_SOURCE_DIR}/src/main.zig" -Mxila=xila.zig
          "-femit-bin=${XILA_APP_NAME}.o"
  DEPENDS ${XILA_APP_SOURCES} xila.zig
  VERBATIM)
add_custom_target("${XILA_APP_NAME}_objects" DEPENDS "${XILA_APP_NAME}.o")
set_source_files_properties("${XILA_APP_NAME}.o" PROPERTIES EXTERNAL_OBJECT TRUE GENERATED TRUE)
add_executable("${XILA_APP_NAME}" "${XILA_APP_NAME}.o")
set_target_properties("${XILA_APP_NAME}" PROPERTIES LINKER_LANGUAGE C)
