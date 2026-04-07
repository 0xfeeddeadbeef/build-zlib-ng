cmake_minimum_required(VERSION 3.16)

file(STRINGS "${CMAKE_CURRENT_LIST_DIR}/zlib-ng-version.txt" _zlib_ng_version_line LIMIT_COUNT 1)
string(REGEX REPLACE "^v" "" BUILD_ZLIB_NG_VERSION "${_zlib_ng_version_line}")

project(build-zlib-ng VERSION ${BUILD_ZLIB_NG_VERSION} LANGUAGES C)

include(GNUInstallDirs)

set(BUILD_SHARED_LIBS ON CACHE BOOL "Build zlib-ng as a shared library" FORCE)
set(WITH_GTEST OFF CACHE BOOL "Disable zlib-ng gtest support in the standalone wrapper" FORCE)

include(${CMAKE_CURRENT_LIST_DIR}/zlib-ng.cmake)

if(NOT TARGET zlib)
    message(FATAL_ERROR "Including zlib-ng.cmake did not create the expected zlib target")
endif()

if(NOT DEFINED fetchzlibng_BINARY_DIR)
    message(FATAL_ERROR "fetchzlibng_BINARY_DIR is not defined after FetchContent_MakeAvailable(fetchzlibng)")
endif()

set(_zlib_public_headers
    ${fetchzlibng_BINARY_DIR}/zlib.h
    ${fetchzlibng_BINARY_DIR}/zconf.h
    ${fetchzlibng_BINARY_DIR}/zlib_name_mangling.h
)

install(TARGETS zlib
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR})

install(FILES ${_zlib_public_headers}
    DESTINATION ${CMAKE_INSTALL_INCLUDEDIR})
