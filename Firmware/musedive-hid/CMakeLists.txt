cmake_minimum_required(VERSION 3.22)
# The version: version.txt, and with -DMUSEDIVE_COMMIT=<hex> (build.sh passes CI's commit) "+g<first 7 digits>", so
# the installer page tells two builds of one version.txt apart. One place for the image, "@version" and the release.
file(STRINGS "${CMAKE_CURRENT_LIST_DIR}/version.txt" MUSEDIVE_VERSION LIMIT_COUNT 1)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${CMAKE_CURRENT_LIST_DIR}/version.txt")
set(MUSEDIVE_COMMIT "" CACHE STRING "Commit added to the version (hex); empty for none")
if(MUSEDIVE_COMMIT STREQUAL "")
    set(PROJECT_VER "${MUSEDIVE_VERSION}")
elseif(MUSEDIVE_COMMIT MATCHES "^[0-9a-f]+$")
    string(SUBSTRING "${MUSEDIVE_COMMIT}" 0 7 commit_short)
    set(PROJECT_VER "${MUSEDIVE_VERSION}+g${commit_short}")
else()
    message(FATAL_ERROR "MUSEDIVE_COMMIT must be a commit hash, not '${MUSEDIVE_COMMIT}'")
endif()
include($ENV{IDF_PATH}/tools/cmake/project.cmake)
# Only main and what it requires: no Wi-Fi app code, no display stack, nothing from the Muse SDK.
idf_build_set_property(MINIMAL_BUILD ON)
project(musedive-hid)
