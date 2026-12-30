set(base_triplet "${CMAKE_CURRENT_LIST_DIR}/../tools/vcpkg/triplets/community/wasm32-emscripten.cmake")
include("${base_triplet}")
list(APPEND VCPKG_HASH_ADDITIONAL_FILES "${base_triplet}" "${CMAKE_CURRENT_LIST_DIR}/../emscripten-version.cmake")
list(APPEND VCPKG_ENV_PASSTHROUGH_UNTRACKED EMSDK_NODE EMSDK_PYTHON EM_CONFIG EM_CACHE)

# Static applications and side modules share the same pthread-enabled archives.
set(VCPKG_C_FLAGS "-fPIC -pthread")
set(VCPKG_CXX_FLAGS "-fPIC -pthread -fwasm-exceptions")
set(VCPKG_LINKER_FLAGS "-pthread -fwasm-exceptions")
