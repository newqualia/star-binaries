# Same release as tools/vcpkg/ports/boost-container, without posix-threads.diff.
# That patch exports -pthread to every consumer of Boost::container.
vcpkg_from_github(
  OUT_SOURCE_PATH SOURCE_PATH
  REPO boostorg/container
  REF boost-${VERSION}
  SHA512 f28ed9808b0ff143b979704fb2e432b9e22e86ebc1ceb3f6e7f9ed6be0d686b77e664193ace6bdeaffd6dfa20187bf0a4ae15d6c246040c92732268c0adabe56
  HEAD_REF master
)

# The synchronized pool exposes thread_mutex in its public header. Select
# Emscripten's libc mutex API in both the library and its callers. Otherwise
# Boost falls through to Win32 when compiling without -pthread.
vcpkg_replace_string("${SOURCE_PATH}/include/boost/container/detail/thread_mutex.hpp"
  "#if defined(BOOST_HAS_PTHREADS)"
  "#if defined(BOOST_HAS_PTHREADS) || defined(__EMSCRIPTEN__)")
boost_configure_and_install(SOURCE_PATH "${SOURCE_PATH}")
