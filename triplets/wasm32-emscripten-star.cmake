set(base_triplet "${CMAKE_CURRENT_LIST_DIR}/../tools/vcpkg/triplets/community/wasm32-emscripten.cmake")
include("${base_triplet}")
list(APPEND VCPKG_HASH_ADDITIONAL_FILES "${base_triplet}" "${CMAKE_CURRENT_LIST_DIR}/../emscripten-version.cmake")
list(APPEND VCPKG_ENV_PASSTHROUGH_UNTRACKED EMSDK_NODE EMSDK_PYTHON EM_CONFIG EM_CACHE)

# Reuse the same single-threaded archives in static and side-module links.
set(VCPKG_C_FLAGS "-fPIC")
set(VCPKG_CXX_FLAGS "-fPIC -fwasm-exceptions")
set(VCPKG_LINKER_FLAGS "-fwasm-exceptions")
