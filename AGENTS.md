# AGENTS.md

## Cursor Cloud specific instructions

### Repository structure

This repository stores the Google Protocol Buffers (protobuf) source tree as a `protobuf.zip` archive. The archive must be extracted before building. The source lives under the `protobuf/` directory inside the extracted archive.

### Build system

The primary build system for development is **CMake** (alternative: Bazel). The C++ toolchain requires **C++17** and **GCC 13+** (Clang is available but requires explicit `libstdc++-13-dev`).

### Extracting and building

```bash
# Extract (only needed once)
unzip -q protobuf.zip -d /workspace/protobuf_extracted

# Configure (from extracted source)
mkdir -p /workspace/protobuf_extracted/protobuf/build
cd /workspace/protobuf_extracted/protobuf/build
cmake .. -DCMAKE_BUILD_TYPE=Debug \
  -Dprotobuf_BUILD_TESTS=ON \
  -Dprotobuf_FORCE_FETCH_DEPENDENCIES=ON \
  -DCMAKE_CXX_STANDARD=17 \
  -DCMAKE_C_COMPILER=gcc \
  -DCMAKE_CXX_COMPILER=g++

# Build (takes ~8 minutes)
cmake --build . --parallel $(nproc)

# Install (makes protoc and libraries available system-wide)
cmake --install . --prefix /usr/local && ldconfig
```

### Running tests

```bash
cd /workspace/protobuf_extracted/protobuf/build
ctest --output-on-failure --parallel $(nproc)
```

There are 4 test targets: `lite-test`, `full-test`, `lazily-build-dependencies-test`, `upb-test`. The full test suite takes ~60-65 seconds.

### Linting

- **clang-format**: A `.clang-format` config (Google style) is present at the source root. Run `clang-format --dry-run --Werror <file>` to check formatting.
- Compiler warnings are enabled by default during the Debug build.

### Gotchas

- The default C++ compiler (`/usr/bin/c++`, Clang 18) may fail to link due to missing `libstdc++`. Always use `-DCMAKE_C_COMPILER=gcc -DCMAKE_CXX_COMPILER=g++` or install `libstdc++-13-dev`.
- `protobuf_FORCE_FETCH_DEPENDENCIES=ON` is required unless abseil-cpp and googletest are installed system-wide; this causes CMake to download them via FetchContent.
- The Python protobuf pip package version must match protoc's version (7.36.0-dev). The PyPI release may not have a matching version, so Python codegen testing may require building from the `python/` directory in the source tree.
