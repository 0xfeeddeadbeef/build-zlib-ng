cmake_minimum_required(VERSION 3.16)

set(_zlib_ng_version_file "${CMAKE_CURRENT_LIST_DIR}/zlib-ng-version.txt")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${_zlib_ng_version_file}")
file(STRINGS "${_zlib_ng_version_file}" _zlib_ng_version_line LIMIT_COUNT 1)
string(REGEX REPLACE "^v" "" BUILD_ZLIB_NG_VERSION "${_zlib_ng_version_line}")

project(build-zlib-ng VERSION ${BUILD_ZLIB_NG_VERSION} LANGUAGES C)

include(GNUInstallDirs)

option(BUILD_ZLIB_NG_HASH_SHARED_LIB_NAME
    "Append the HEAD commit hash to shared library filenames; reconfigure after changing commits" OFF)
set(BUILD_ZLIB_NG_SHARED_LIB_COMMIT_HASH "" CACHE STRING
    "Short git commit hash to append when BUILD_ZLIB_NG_HASH_SHARED_LIB_NAME is enabled")

function(_build_zlib_ng_resolve_commit_hash out_var)
    if(NOT BUILD_ZLIB_NG_SHARED_LIB_COMMIT_HASH STREQUAL "")
        set(_build_zlib_ng_commit_hash "${BUILD_ZLIB_NG_SHARED_LIB_COMMIT_HASH}")
    else()
        find_package(Git QUIET)
        if(GIT_FOUND)
            execute_process(
                COMMAND "${GIT_EXECUTABLE}" -C "${CMAKE_CURRENT_LIST_DIR}" rev-parse --short=12 HEAD
                OUTPUT_VARIABLE _build_zlib_ng_commit_hash
                RESULT_VARIABLE _build_zlib_ng_git_result
                OUTPUT_STRIP_TRAILING_WHITESPACE)
        endif()

        if(NOT GIT_FOUND OR NOT _build_zlib_ng_git_result EQUAL 0 OR _build_zlib_ng_commit_hash STREQUAL "")
            message(FATAL_ERROR
                "BUILD_ZLIB_NG_HASH_SHARED_LIB_NAME requires a git checkout. "
                "Set BUILD_ZLIB_NG_SHARED_LIB_COMMIT_HASH explicitly when git metadata is unavailable.")
        endif()
    endif()

    string(STRIP "${_build_zlib_ng_commit_hash}" _build_zlib_ng_commit_hash)
    string(TOLOWER "${_build_zlib_ng_commit_hash}" _build_zlib_ng_commit_hash)
    if(NOT _build_zlib_ng_commit_hash MATCHES "^[0-9a-f]+$")
        message(FATAL_ERROR
            "BUILD_ZLIB_NG_SHARED_LIB_COMMIT_HASH must contain only hexadecimal characters: ${_build_zlib_ng_commit_hash}")
    endif()

    set(${out_var} "${_build_zlib_ng_commit_hash}" PARENT_SCOPE)
endfunction()

set(BUILD_SHARED_LIBS ON CACHE BOOL "Build zlib-ng as a shared library" FORCE)
set(WITH_GTEST OFF CACHE BOOL "Disable zlib-ng gtest support in the standalone wrapper" FORCE)

include(${CMAKE_CURRENT_LIST_DIR}/zlib-ng.cmake)

if(NOT TARGET zlib)
    message(FATAL_ERROR "Including zlib-ng.cmake did not create the expected zlib target")
endif()

if(NOT DEFINED fetchzlibng_BINARY_DIR)
    message(FATAL_ERROR "fetchzlibng_BINARY_DIR is not defined after FetchContent_MakeAvailable(fetchzlibng)")
endif()

if(BUILD_SHARED_LIBS AND BUILD_ZLIB_NG_HASH_SHARED_LIB_NAME)
    _build_zlib_ng_resolve_commit_hash(_build_zlib_ng_commit_hash)
    set(_build_zlib_ng_shared_library_basename "zlib-ng-${_build_zlib_ng_commit_hash}")
    set(_build_zlib_ng_shared_library_filename
        "${_build_zlib_ng_shared_library_basename}${CMAKE_SHARED_LIBRARY_SUFFIX}")

    set_target_properties(zlib PROPERTIES
        OUTPUT_NAME "${_build_zlib_ng_shared_library_basename}"
        PREFIX ""
        SUFFIX "${CMAKE_SHARED_LIBRARY_SUFFIX}")

    if(WIN32)
        target_compile_definitions(zlib PRIVATE
            BUILD_ZLIB_NG_RESOURCE_FILENAME=\"${_build_zlib_ng_shared_library_filename}\")
    else()
        # Empty strings still add version separators to the filename and loader name.
        set_property(TARGET zlib PROPERTY VERSION)
        set_property(TARGET zlib PROPERTY SOVERSION)
    endif()

    message(STATUS "Using hashed shared library filename: ${_build_zlib_ng_shared_library_filename}")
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
