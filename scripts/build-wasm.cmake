cmake_minimum_required(VERSION 3.25)
get_filename_component(root "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
set(triplet wasm32-emscripten-star)
set(output "${root}/out/${triplet}")
set(vcpkg_root "${root}/tools/vcpkg")
set(ENV{VCPKG_ROOT} "${vcpkg_root}")

function(run)
  execute_process(COMMAND ${ARGV} WORKING_DIRECTORY "${root}" COMMAND_ERROR_IS_FATAL ANY)
endfunction()

file(READ "${root}/vcpkg.json" manifest)
string(JSON baseline GET "${manifest}" builtin-baseline)
if(NOT EXISTS "${vcpkg_root}/.git")
  message(FATAL_ERROR "Run git submodule update --init --recursive before building Wasm dependencies")
endif()
execute_process(COMMAND git -C "${vcpkg_root}" rev-parse HEAD
  OUTPUT_VARIABLE revision OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
if(NOT revision STREQUAL baseline)
  message(FATAL_ERROR "vcpkg submodule and builtin-baseline must match")
endif()
include("${CMAKE_CURRENT_LIST_DIR}/prepare-emscripten.cmake")

if(CMAKE_HOST_WIN32)
  set(vcpkg "${vcpkg_root}/vcpkg.exe")
  set(bootstrap cmd /c "${vcpkg_root}/bootstrap-vcpkg.bat")
else()
  set(vcpkg "${vcpkg_root}/vcpkg")
  set(bootstrap bash "${vcpkg_root}/bootstrap-vcpkg.sh")
endif()
if(NOT EXISTS "${vcpkg}")
  run(${bootstrap} -disableMetrics)
endif()
find_program(ninja NAMES ninja ninja-build)
if(NOT ninja)
  execute_process(COMMAND "${vcpkg}" fetch ninja WORKING_DIRECTORY "${root}"
    OUTPUT_VARIABLE ninja OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
  file(TO_CMAKE_PATH "${ninja}" ninja)
endif()
run("${vcpkg}" install "--triplet=${triplet}" "--overlay-ports=${root}/ports-wasm"
  "--x-manifest-root=${root}" "--x-install-root=${output}/installed")

# Package only the target headers, static libraries and package metadata.
set(installed "${output}/installed/${triplet}")
set(base "star-binaries-${triplet}-sdk")
set(sdk "${output}/${base}")
set(archive "${output}/${base}.zip")
set(relocated "${output}/relocated")
file(REMOVE "${archive}" "${archive}.sha256")
file(REMOVE_RECURSE "${sdk}" "${relocated}/${base}")
file(COPY "${installed}/include" "${installed}/lib" "${installed}/share" DESTINATION "${sdk}"
  PATTERN "share/doc" EXCLUDE PATTERN "share/man" EXCLUDE)
file(COPY "${installed}/debug/lib" DESTINATION "${sdk}/debug")
file(GLOB_RECURSE binaries "${sdk}/*.so" "${sdk}/*.so.*" "${sdk}/*.dll" "${sdk}/*.dylib"
  "${sdk}/*.exe" "${sdk}/*.wasm")
if(binaries)
  message(FATAL_ERROR "Unexpected binaries in static Wasm SDK: ${binaries}")
endif()

execute_process(COMMAND git -C "${root}" rev-parse HEAD
  OUTPUT_VARIABLE source_revision OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
file(COPY "${root}/vcpkg.json" "${root}/vcpkg-configuration.json" "${root}/emscripten-version.cmake"
  "${root}/ports" "${root}/ports-wasm" DESTINATION "${sdk}/provenance")
file(COPY "${root}/triplets/${triplet}.cmake" DESTINATION "${sdk}/provenance/triplets")
file(WRITE "${sdk}/provenance/build.txt"
  "source=${source_revision}\nvcpkg=${revision}\ntriplet=${triplet}\nconfigurations=Release,Debug\n"
  "linkage=static\nemscripten=${STAR_EMSCRIPTEN_VERSION}\npic=true\nexceptions=wasm\npthreads=false\n"
  "cmake=${CMAKE_VERSION}\nhost=${CMAKE_HOST_SYSTEM_NAME}\n")
execute_process(COMMAND "${CMAKE_COMMAND}" -E tar cf "${archive}" --format=zip "${base}"
  WORKING_DIRECTORY "${output}" COMMAND_ERROR_IS_FATAL ANY)
file(ARCHIVE_EXTRACT INPUT "${archive}" DESTINATION "${relocated}")

# Both configurations must work from the extracted archive without vcpkg.
foreach(configuration Release Debug)
  string(TOLOWER "${configuration}" name)
  set(build "${output}/consumer-${name}")
  run("${emcmake}" "${CMAKE_COMMAND}" --fresh -G Ninja -S "${root}/tests/wasm" -B "${build}"
    "-DCMAKE_MAKE_PROGRAM=${ninja}" "-DCMAKE_BUILD_TYPE=${configuration}"
    "-DSTAR_SDK_ROOT=${relocated}/${base}")
  run("${CMAKE_COMMAND}" --build "${build}")
  run("${CMAKE_CTEST_COMMAND}" --test-dir "${build}" --no-tests=error --output-on-failure)
endforeach()

file(SHA256 "${archive}" checksum)
file(WRITE "${archive}.sha256" "${checksum}  ${base}.zip\n")
message(STATUS "Wasm SDK: ${archive}")
