# protobuf_zip

This repository packages Google Protocol Buffers C++ shared libraries for
Windows ARM64 as a zip archive.

## Build package

Use the GitHub Actions workflow **Build Protobuf Windows ARM64 DLL Package** to
build and publish an archive from a Windows runner with the Visual Studio ARM64
toolchain.

1. Open the workflow in GitHub Actions.
2. Run it manually with:
   - `protobuf_ref`: protobuf tag or branch to build, for example `v34.1`.
   - `build_type`: CMake configuration, usually `Release`.
3. Download the uploaded artifact. The artifact contains:
   - `protobuf-<ref>-windows-arm64-cpp-dll.zip`
   - `protobuf-<ref>-windows-arm64-cpp-dll.zip.sha256`

When the workflow runs for a tag matching `protobuf-windows-arm64-*`, it also
attaches the zip archive and checksum to a GitHub release for that tag.

## Local Windows build

On a Windows machine with Visual Studio 2022, CMake, Git, and PowerShell 7:

```powershell
./scripts/build-protobuf-windows-arm64.ps1 -ProtobufRef v34.1 -BuildType Release
```

The script clones protobuf, configures CMake with `-A ARM64` and
`protobuf_BUILD_SHARED_LIBS=ON`, installs the build output, verifies DLL and
`.lib` files are present, and writes the package under `artifacts/`.

Consumers linking against these DLLs must define `PROTOBUF_USE_DLLS`.
