cmake_minimum_required(VERSION 3.25)
include("${CMAKE_CURRENT_LIST_DIR}/../emscripten-version.cmake")
find_package(Python3 REQUIRED COMPONENTS Interpreter)

function(star_install_emsdk directory)
  file(LOCK "${directory}.lock" GUARD FUNCTION TIMEOUT 900)
  if(NOT EXISTS "${directory}/.git")
    execute_process(COMMAND git clone --depth 1 --branch "${STAR_EMSCRIPTEN_VERSION}"
      https://github.com/emscripten-core/emsdk.git "${directory}"
      COMMAND_ERROR_IS_FATAL ANY)
  endif()
  execute_process(COMMAND git -C "${directory}" rev-parse HEAD
    OUTPUT_VARIABLE revision OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
  if(NOT revision STREQUAL STAR_EMSDK_REVISION)
    message(FATAL_ERROR "Unexpected emsdk revision ${revision} in ${directory}")
  endif()
  if(NOT EXISTS "${directory}/.emscripten")
    foreach(action install activate)
      execute_process(COMMAND "${Python3_EXECUTABLE}" emsdk.py "${action}" "${STAR_EMSCRIPTEN_VERSION}"
        WORKING_DIRECTORY "${directory}" COMMAND_ERROR_IS_FATAL ANY)
    endforeach()
  endif()
endfunction()

# Only install into our versioned cache. Never switch an existing user's SDK.
if(NOT DEFINED EMSDK)
  set(EMSDK "$ENV{EMSDK}")
endif()
if(NOT EMSDK)
  get_filename_component(EMSDK
    "${CMAKE_CURRENT_LIST_DIR}/../out/tools/emsdk-${STAR_EMSCRIPTEN_VERSION}" ABSOLUTE)
  star_install_emsdk("${EMSDK}")
endif()
file(TO_CMAKE_PATH "${EMSDK}" EMSDK)
cmake_path(ABSOLUTE_PATH EMSDK NORMALIZE)
set(emscripten "${EMSDK}/upstream/emscripten")
if(NOT EXISTS "${EMSDK}/.emscripten" OR NOT EXISTS "${emscripten}/emscripten-version.txt")
  message(FATAL_ERROR "Expected an activated Emscripten ${STAR_EMSCRIPTEN_VERSION} SDK at ${EMSDK}")
endif()
file(READ "${emscripten}/emscripten-version.txt" version_file)
string(JSON installed_version GET "${version_file}")
if(NOT installed_version STREQUAL STAR_EMSCRIPTEN_VERSION)
  message(FATAL_ERROR "Expected Emscripten ${STAR_EMSCRIPTEN_VERSION}, found ${installed_version} in ${EMSDK}")
endif()

# Scope compiler selection to this process and its children. emcmake selects
# the Node executable from this SDK's configuration for CTest.
set(ENV{EMSDK} "${EMSDK}")
set(ENV{EMSCRIPTEN_ROOT} "${emscripten}")
set(ENV{EM_CONFIG} "${EMSDK}/.emscripten")
if(CMAKE_HOST_WIN32)
  # The emcc launcher otherwise falls back to python.exe, which can be a Store alias.
  set(ENV{EMSDK_PYTHON} "${Python3_EXECUTABLE}")
endif()
find_program(emcc emcc PATHS "${emscripten}" NO_DEFAULT_PATH REQUIRED)
find_program(emcmake emcmake PATHS "${emscripten}" NO_DEFAULT_PATH REQUIRED)
execute_process(COMMAND "${emcc}" --version COMMAND_ERROR_IS_FATAL ANY)
message(STATUS "Emscripten SDK: ${EMSDK}")
