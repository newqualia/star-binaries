cmake_minimum_required(VERSION 3.25)
project(StarBinariesWasmConsumer LANGUAGES CXX)

if(NOT EMSCRIPTEN OR NOT CMAKE_SIZEOF_VOID_P EQUAL 4)
  message(FATAL_ERROR "Configure the consumer with Emscripten for wasm32")
endif()
if(NOT CMAKE_BUILD_TYPE MATCHES "^(Release|Debug)$")
  message(FATAL_ERROR "Pass CMAKE_BUILD_TYPE=Release or Debug")
endif()
if(NOT IS_ABSOLUTE "${STAR_SDK_ROOT}")
  message(FATAL_ERROR "Pass -DSTAR_SDK_ROOT=<absolute wasm32 dependency prefix>")
endif()

get_property(supports_shared GLOBAL PROPERTY TARGET_SUPPORTS_SHARED_LIBS)
if(NOT supports_shared)
  message(FATAL_ERROR "The Wasm consumer needs CMake and Emscripten with shared library support")
endif()

set(CMAKE_CXX_EXTENSIONS OFF)
add_library(wasm_abi INTERFACE)
target_compile_features(wasm_abi INTERFACE cxx_std_20)
target_compile_options(wasm_abi INTERFACE -fPIC -pthread -fwasm-exceptions)
target_link_options(wasm_abi INTERFACE -pthread -fwasm-exceptions)

# Compile the SDK checks once and run the same suite with both link modes.
add_library(wasm_checks OBJECT main.cpp)
target_link_libraries(wasm_checks PUBLIC wasm_abi)

include(../consumer/boost.cmake)
star_test_boost(wasm_checks "${STAR_SDK_ROOT}" STATIC_LIBRARY "${CMAKE_BUILD_TYPE}")
include(../consumer/stdexec.cmake)
star_test_stdexec(wasm_checks "${STAR_SDK_ROOT}")
include(../consumer/gsl.cmake)
star_test_gsl(wasm_checks "${STAR_SDK_ROOT}")
include(../consumer/eigen.cmake)
star_test_eigen(wasm_checks "${STAR_SDK_ROOT}")

add_executable(wasm_consumer worker.cpp)
target_link_libraries(wasm_consumer PRIVATE Eigen3::Eigen)

add_library(wasm_worker SHARED worker.cpp)
set_target_properties(wasm_worker PROPERTIES PREFIX "" SUFFIX ".wasm")
target_link_libraries(wasm_worker PRIVATE wasm_abi Eigen3::Eigen)
target_link_options(wasm_worker PRIVATE -sSIDE_MODULE=2)
add_executable(wasm_consumer_dynamic)
target_link_libraries(wasm_consumer_dynamic PRIVATE wasm_worker)
target_link_options(wasm_consumer_dynamic PRIVATE -sMAIN_MODULE=2)

foreach(target wasm_consumer wasm_consumer_dynamic)
  target_link_libraries(${target} PRIVATE wasm_checks)
  # The concurrent map test starts two threads before joining either one.
  target_link_options(${target} PRIVATE
    -sENVIRONMENT=node,worker -sPTHREAD_POOL_SIZE=2 -sALLOW_MEMORY_GROWTH=0 -sEXIT_RUNTIME=1)
endforeach()

enable_testing()
add_test(NAME dependencies.wasm COMMAND wasm_consumer --log_level=test_suite)
add_test(NAME dependencies.wasm.dynamic COMMAND wasm_consumer_dynamic --log_level=test_suite)
set_tests_properties(dependencies.wasm dependencies.wasm.dynamic PROPERTIES TIMEOUT 60)
