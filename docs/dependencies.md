# Dependency SDKs

The [manifest](../vcpkg.json) selects Boost.Container, Boost.Unordered,
Boost.DynamicBitset, Boost.Test (`boost-test`), stdexec, Microsoft GSL (`ms-gsl`)
and Eigen (`eigen3`). Versions come from its pinned baseline and the
[stdexec overlay](../ports/stdexec/README.md). V8 is built and
packaged separately; see [V8 SDKs](v8.md).

## Targets and validation

All targets build Release and Debug. Tests consume a relocated SDK without a
vcpkg toolchain and check Boost containers, compiled PMR symbols, Boost.Test
output comparison, stdexec sender composition, coroutine results, errors, stopping and thread scheduling,
Microsoft GSL contracts, `span` and `not_null`, and Eigen matrix multiplication
and linear solves.

The ordinary dependency consumer does not link V8. On mobile, `star_smoke_main`
is the entry called by the Android/iOS launcher; its body comes from
`tests/consumer/main.cpp`. The separate V8 consumer supplies its own entry and
only reuses the iOS launcher.

| Triplet | Toolchain / target | Linkage | CI validation |
| --- | --- | --- | --- |
| x64-windows-star | Visual Studio C++ tools and Windows SDK | DLL, /MD or /MDd CRT | Execute both configurations |
| arm64-osx-star | Apple Silicon, Xcode tools; macOS 13.0 | dylib | Execute both configurations |
| arm64-android-star | NDK 30.0.16248370; API 28, arm64-v8a | Static, c++_static | Compile/link |
| x64-android-star | Same NDK/API; x86_64 | Static, c++_static | Execute on API 28 emulator |
| arm64-ios-star | Apple Silicon, full Xcode; iOS 15.0 | Static | Compile/link unsigned App |
| arm64-ios-simulator-star | Same Xcode/target; iphonesimulator | Static | Execute App in available simulator |
| wasm32-emscripten-star | [Pinned Emscripten](../emscripten-version.cmake) on Windows x64 and macOS arm64 | Static | Run both configurations in Node.js on each host |

Deployment targets are build settings, not proof of execution on the oldest OS.
stdexec, Microsoft GSL and Eigen are header-only on all targets; the linkage
column applies to compiled libraries.
CI does not cover physical ARM64 mobile devices, signing, App Store submission,
APK/AAB packaging or JNI integration. Device and simulator libraries are distinct.

## Build locally

Install Git, CMake 3.24+ and the target toolchain; put `cmake` and `ctest` on PATH.
Run all commands from the repository root:

```sh
git submodule update --init --recursive
```

### Windows and macOS

Run the command for the current host:

```sh
cmake -DTRIPLET=x64-windows-star -P scripts/build.cmake
cmake -DTRIPLET=arm64-osx-star -P scripts/build.cmake
```

The [desktop script](../scripts/build.cmake) bootstraps vcpkg, packages the target
installation, then tests SDK consumption and runtime deployment. Test executables
are not included in the published packages.

### Android

Install Ninja and set `ANDROID_NDK_HOME`. Runtime tests additionally need
platform-tools (`adb`) and a matching emulator/device. PowerShell example:

```powershell
$env:ANDROID_NDK_HOME = "$env:LOCALAPPDATA/Android/Sdk/ndk/30.0.16248370"
cmake -DTRIPLET=arm64-android-star -P scripts/build-android.cmake
adb devices
cmake -DTRIPLET=x64-android-star -DANDROID_SERIAL=emulator-5554 -P scripts/build-android.cmake
```

The same CMake commands work on Linux/macOS with the equivalent environment
variable. x64 requires a device serial; arm64 optionally accepts one. The device
must match the ABI and API 28+, and the consumer must exit successfully with
`STAR_ANDROID_SMOKE_PASSED` within 120 seconds.

### iOS

Use an Apple Silicon Mac with full Xcode selected:

```sh
cmake -DTRIPLET=arm64-ios-star -P scripts/build-ios.cmake
xcrun simctl list devices available
xcrun simctl bootstatus <uuid> -b
cmake -DTRIPLET=arm64-ios-simulator-star -DSIMULATOR_UDID=<uuid> -P scripts/build-ios.cmake
xcrun simctl shutdown <uuid>
```

The ordinary iOS script expects a booted simulator; its CI workflow starts one
before building. No signing credentials are needed for these checks.
See [simulator troubleshooting](v8.md#simulator-troubleshooting) for timeouts
and logs.

### Wasm32 SDK

Use CMake 3.25+, Python 3 and the host build tools required by vcpkg. The dynamic
consumer requires shared library support. Emscripten 7.0.5 disables it with
CMake 4.2.0–4.2.5 and 4.3.0–4.3.2. After initializing the submodule, run the
following command from the repository root.

```sh
cmake -P scripts/build-wasm.cmake
```

The script prepares the official [emsdk](https://emscripten.org/docs/tools_reference/emsdk.html)
in `out/tools/emsdk-7.0.5` using the [pinned installer and compiler](../emscripten-version.cmake).
It uses Ninja from PATH or asks vcpkg for Ninja. To prepare just the toolchain,
run `cmake -P scripts/prepare-emscripten.cmake`. Both commands select the tools
for their own processes only. To reuse an activated SDK, pass
`-DEMSDK=/path/to/emsdk` before `-P` or set the `EMSDK` environment variable.
An incompatible version fails the check and leaves that installation unchanged.

The script creates `star-binaries-wasm32-emscripten-star-sdk.zip` in
`out/wasm32-emscripten-star/`. One archive contains the headers, CMake packages,
static libraries for Release and Debug, licenses and build provenance. The
compiler and Node.js remain in emsdk.

**Build SDK** builds the same wasm32 target independently on Windows and macOS.
Each host tests its own archive. Both jobs must pass before packaging completes.
Only the Windows job uploads its ZIP and checksum. Release checks for
`host=Windows` in the archive's `provenance/build.txt`. This field identifies
the build machine. The target is wasm32 on both hosts.

The [triplet](../triplets/wasm32-emscripten-star.cmake) builds one set of static
libraries with pthreads, position-independent code and Wasm C++ exceptions.
The script extracts the ZIP into `relocated/` and builds the
[C++20 consumer](../tests/wasm) against that copy. It writes the `.zip.sha256`
file after both link modes pass in Release and Debug under Node.js.
To repeat the tests without rebuilding, run

```sh
ctest --test-dir out/wasm32-emscripten-star/consumer-release -V
ctest --test-dir out/wasm32-emscripten-star/consumer-debug -V
```

The consumer uses fixed-size shared linear memory. Pointers and `size_t` occupy
four bytes even on a 64-bit host. `double` and `int64_t` still occupy eight bytes.
Both suites insert into a Boost concurrent map from two threads and check the
thread used by `exec::single_thread_context`. A worker scales a vector in the
main thread's memory with Eigen. `dependencies.wasm` links this function
statically. `dependencies.wasm.dynamic` calls it in a side module loaded at
startup with `MAIN_MODULE=2` and `SIDE_MODULE=2`. Emscripten still marks
[dynamic linking with pthreads](https://emscripten.org/docs/compiling/Dynamic-Linking.html#pthreads-support)
as experimental.

## Package layout

Outputs are in `out/<triplet>/`, named `star-binaries-<triplet>-<suffix>.zip`
with matching `.zip.sha256` files.

| Suffix | Contents |
| --- | --- |
| sdk | Headers, CMake exports, Release libraries, Debug libraries under debug/, licenses and provenance |
| release-runtime / debug-runtime | Desktop dynamic libraries for the selected configuration |
| release-symbols / debug-symbols | Available desktop PDB/dSYM files; omitted when absent |

Mobile and wasm32 targets produce static SDKs only. Desktop runtime packages
flatten the selected configuration into `bin/` and `lib/`. Symbol packaging
does not generate dSYMs or strip embedded debug information. Packages exclude
vcpkg itself and host tools.

Checksums and CI package artifacts are emitted after consumer validation succeeds.
For distribution, follow the [release guide](release.md).

## Consume an SDK

Verify the checksum, extract the SDK, and select the matching architecture and
configuration. Set `CMAKE_PREFIX_PATH` to its root. Desktop example:

```cmake
find_package(Boost 1.90 CONFIG REQUIRED COMPONENTS container unordered dynamic_bitset)
target_link_libraries(your_target PRIVATE
    Boost::container Boost::unordered Boost::dynamic_bitset)
```

Use `--config Release|Debug` or `CMAKE_BUILD_TYPE` as appropriate. Match the
Windows CRT to the selected configuration. Deploy dynamic dependencies with the
application; Microsoft's CRT is not bundled. Windows Debug libraries require
the developer debug CRT.

Mobile and wasm32 consumers use the platform toolchain and the SDK's static
Boost.Container. Make the SDK prefix available to Boost's transitive packages.

```cmake
list(PREPEND CMAKE_PREFIX_PATH "${STAR_SDK_ROOT}")
list(PREPEND CMAKE_FIND_ROOT_PATH "${STAR_SDK_ROOT}")
find_package(Boost 1.90 CONFIG REQUIRED COMPONENTS container unordered dynamic_bitset
    PATHS "${STAR_SDK_ROOT}/share/boost"
    NO_DEFAULT_PATH NO_CMAKE_FIND_ROOT_PATH)
target_link_libraries(your_target PRIVATE
    Boost::container Boost::unordered Boost::dynamic_bitset)
```

Android uses `ANDROID_PLATFORM=android-28`, the matching `ANDROID_ABI`, and
`ANDROID_STL=c++_static`. iOS uses the matching `iphoneos` or `iphonesimulator`
sysroot. Keep STL/linkage choices consistent with other native dependencies;
the separate Android V8 SDK uses `c++_shared`.

For wasm32, use the Emscripten version recorded in `provenance/build.txt`.
Set `STAR_SDK_ROOT` to the extracted `star-binaries-wasm32-emscripten-star-sdk`
directory. Compile C++ with `-fPIC -pthread -fwasm-exceptions` and link both
main and side modules with `-pthread -fwasm-exceptions`. The SDK records
`pthreads=true` in its provenance. Applications choose the worker pool size
at link time. The consumer prestarts two workers for its synchronous joins.
Browser deployments require [cross-origin isolation for shared memory](https://emscripten.org/docs/porting/pthreads.html),
even when the application starts no additional threads.

For complete relocated lookup and deployment checks, see the
[desktop](../tests/consumer/CMakeLists.txt), [Android](../tests/android/CMakeLists.txt),
[iOS](../tests/ios/CMakeLists.txt) and [wasm32](../tests/wasm/CMakeLists.txt)
consumers, including [Boost lookup](../tests/consumer/boost.cmake),
[stdexec lookup](../tests/consumer/stdexec.cmake),
[GSL lookup](../tests/consumer/gsl.cmake) and
[Eigen lookup](../tests/consumer/eigen.cmake).

### Boost.Test

Link test executables to the SDK's compiled Boost.Test framework. The target
selects the shared library on Windows and macOS and the static library on
Android, iOS and wasm32.

```cmake
find_package(Boost 1.90 CONFIG REQUIRED COMPONENTS unit_test_framework)
target_link_libraries(your_tests PRIVATE Boost::unit_test_framework)
```

### Eigen

The pinned vcpkg baseline selects Eigen 5.0.1 (the port is named `eigen3`).
SDKs include headers under `include/eigen3`, the CMake package and license under
`share/eigen3`. No Eigen DLL or separate Debug binary is needed. Consumers use:

```cmake
find_package(Eigen3 5.0.1 CONFIG REQUIRED)
target_link_libraries(your_target PRIVATE Eigen3::Eigen)
```

Include headers as `<Eigen/Core>` or the required Eigen module; the target
supplies the include directory. For cross builds with root-only package lookup,
add `PATHS "${STAR_SDK_ROOT}/share/eigen3" NO_DEFAULT_PATH NO_CMAKE_FIND_ROOT_PATH`
to `find_package`, as in the consumer check.

### Microsoft GSL

The pinned vcpkg baseline selects Microsoft GSL 4.2.2. SDKs include `include/gsl`,
the CMake package under `share/Microsoft.GSL`, and its license under
`share/ms-gsl`. No GSL DLL or separate
Debug binary is needed. Consumers use the packaged target:

```cmake
find_package(Microsoft.GSL CONFIG REQUIRED)
target_link_libraries(your_target PRIVATE Microsoft.GSL::GSL)
```

For cross builds with root-only package lookup, add
`PATHS "${STAR_SDK_ROOT}/share/Microsoft.GSL" NO_DEFAULT_PATH NO_CMAKE_FIND_ROOT_PATH`
to `find_package`, as in the consumer check. `<gsl/assert>` provides `Expects`
and `Ensures`; both remain active in Release and terminate on contract failure.
Consumers must update their SDK release/checksum lock after a new SDK is
published; existing released packages do not acquire this dependency retroactively.

### stdexec

The SDK includes `<stdexec/execution.hpp>`, `<exec/task.hpp>` and the upstream
`STDEXEC::stdexec` CMake target. It requires C++20 and a compatible compiler:

```cmake
find_package(stdexec CONFIG REQUIRED)
target_link_libraries(your_target PRIVATE STDEXEC::stdexec)
```

Use `PUBLIC` when your public headers expose stdexec types. This interface target
propagates headers, compile options and upstream system dependencies such as
`Threads::Threads`; it does not link a stdexec static or dynamic library.
Keep the SDK version, compile definitions and C++ ABI consistent across modules.
Coroutine use across DLLs still requires an explicit lifetime/unload contract;
the SDK smoke test does not validate that contract.

The overlay disables the compiled `parallel_scheduler` backend. Applications
own their schedulers and execution resources; `exec::system_context` requiring
that backend is not part of the supported package. Optional Asio, TBB, Taskflow
and GPU integrations are not enabled or tested. Consumers do not build stdexec
or fetch its build tools. Overlay sources and patches are included in SDK provenance.

## Dependency maintenance

- Update the [vcpkg submodule](../tools/vcpkg) revision and manifest baseline
  together. CI uses the recorded revision, not submodule `--remote`.
- Put project overrides in [triplets](../triplets) or registered overlays in
  [vcpkg-configuration.json](../vcpkg-configuration.json).
- Preserve license files and provenance. Hosted toolchain images can change;
  pinned sources alone do not guarantee identical binaries.
- Upgrade downstream tag/checksum locks explicitly after publishing a new version.
