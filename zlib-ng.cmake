 # IMPORTANT: do not use add_compile_options(), add_definitions() or similar functions here since it will leak to the including projects

include(FetchContent)

FetchContent_Declare(
    fetchzlibng
    SOURCE_DIR "${CMAKE_CURRENT_LIST_DIR}/zlib-ng")

# Keep BUILD_TESTING and other zlib-ng options local to the dependency.
function(_build_zlib_ng_make_available)
    set(ZLIB_COMPAT ON)
    set(BUILD_TESTING OFF)

    # TODO: Turn back on when Linux kernels with proper RISC-V extension detection (>= 6.5) are more commonplace
    set(WITH_RVV OFF)
    # We don't support ARMv6 and the check works incorrectly when compiling for ARMv7 w/ Thumb instruction set
    set(WITH_ARMV6 OFF)

    set(BUILD_SHARED_LIBS ON)
    set(SKIP_INSTALL_ALL ON)
    FetchContent_MakeAvailable(fetchzlibng)
endfunction()

_build_zlib_ng_make_available()
FetchContent_GetProperties(fetchzlibng)

target_compile_options(zlib-ng PRIVATE $<$<COMPILE_LANG_AND_ID:C,Clang,AppleClang>:-Wno-unused-command-line-argument>) # Make sure MacOS respects ignoring unused CLI arguments
target_compile_options(zlib-ng PRIVATE $<$<COMPILE_LANG_AND_ID:C,Clang,AppleClang>:-Wno-logical-op-parentheses>) # place parentheses around the '&&' expression to silence this warning
target_compile_options(zlib-ng PRIVATE $<$<COMPILE_LANG_AND_ID:C,MSVC>:/wd4127>) # warning C4127: conditional expression is constant
target_compile_options(zlib-ng PRIVATE $<$<COMPILE_LANG_AND_ID:C,MSVC>:/guard:cf>) # Enable CFG always for zlib-ng so we don't need to build two flavors.

set_target_properties(zlib-ng PROPERTIES DEBUG_POSTFIX "") # Workaround: zlib's debug lib name is zlibd.lib
