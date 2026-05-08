param(
    [string]$ProtobufRef = "v34.1",
    [ValidateSet("Debug", "Release", "RelWithDebInfo", "MinSizeRel")]
    [string]$BuildType = "Release",
    [string]$Generator = "Visual Studio 17 2022",
    [string]$Architecture = "ARM64",
    [string]$OutputRoot = ""
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Invoke-LoggedCommand {
    param(
        [Parameter(Mandatory = $true)]
        [string]$FilePath,
        [Parameter(ValueFromRemainingArguments = $true)]
        [string[]]$Arguments
    )

    Write-Host "+ $FilePath $($Arguments -join ' ')"
    & $FilePath @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$FilePath failed with exit code $LASTEXITCODE"
    }
}

function Remove-PathIfPresent {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (Test-Path -LiteralPath $Path) {
        Remove-Item -LiteralPath $Path -Recurse -Force
    }
}

$RepositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
if ([string]::IsNullOrWhiteSpace($OutputRoot)) {
    $OutputRoot = Join-Path $RepositoryRoot "artifacts"
}

$WorkRoot = Join-Path $RepositoryRoot ".build"
$SourceDir = Join-Path $WorkRoot "protobuf-src"
$BuildDir = Join-Path $WorkRoot "protobuf-build-windows-arm64"
$InstallDir = Join-Path $WorkRoot "protobuf-install-windows-arm64"
$SafeRef = $ProtobufRef -replace "[^A-Za-z0-9_.-]", "_"
$PackageName = "protobuf-$SafeRef-windows-arm64-cpp-dll"
$PackageDir = Join-Path $OutputRoot $PackageName
$ZipPath = Join-Path $OutputRoot "$PackageName.zip"
$Sha256Path = "$ZipPath.sha256"

New-Item -ItemType Directory -Path $WorkRoot, $OutputRoot -Force | Out-Null
Remove-PathIfPresent -Path $SourceDir
Remove-PathIfPresent -Path $BuildDir
Remove-PathIfPresent -Path $InstallDir
Remove-PathIfPresent -Path $PackageDir
Remove-PathIfPresent -Path $ZipPath
Remove-PathIfPresent -Path $Sha256Path

Invoke-LoggedCommand git clone --recursive --branch $ProtobufRef --depth 1 https://github.com/protocolbuffers/protobuf.git $SourceDir
Invoke-LoggedCommand git -C $SourceDir submodule update --init --recursive --depth 1

$ProtobufSha = (& git -C $SourceDir rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0) {
    throw "git rev-parse failed with exit code $LASTEXITCODE"
}

$ConfigureArgs = @(
    "-S", $SourceDir,
    "-B", $BuildDir,
    "-G", $Generator,
    "-A", $Architecture,
    "-DCMAKE_INSTALL_PREFIX=$InstallDir",
    "-DCMAKE_CONFIGURATION_TYPES=$BuildType",
    "-Dprotobuf_BUILD_SHARED_LIBS=ON",
    "-Dprotobuf_BUILD_TESTS=OFF",
    "-Dprotobuf_BUILD_EXAMPLES=OFF",
    "-Dprotobuf_INSTALL=ON",
    "-DABSL_ENABLE_INSTALL=ON"
)

Invoke-LoggedCommand cmake @ConfigureArgs
Invoke-LoggedCommand cmake --build $BuildDir --config $BuildType --parallel
Invoke-LoggedCommand cmake --install $BuildDir --config $BuildType

$Dlls = @(Get-ChildItem -LiteralPath $InstallDir -Filter "*.dll" -Recurse -File)
$ImportLibs = @(Get-ChildItem -LiteralPath $InstallDir -Filter "*.lib" -Recurse -File)
if ($Dlls.Count -eq 0) {
    throw "The install tree does not contain any DLL files."
}
if ($ImportLibs.Count -eq 0) {
    throw "The install tree does not contain any import library (.lib) files."
}

New-Item -ItemType Directory -Path $PackageDir -Force | Out-Null
Copy-Item -Path (Join-Path $InstallDir "*") -Destination $PackageDir -Recurse -Force

$BuildInfo = @(
    "Package: $PackageName",
    "Protobuf ref: $ProtobufRef",
    "Protobuf commit: $ProtobufSha",
    "Target: Windows ARM64",
    "Build type: $BuildType",
    "CMake generator: $Generator",
    "CMake architecture: $Architecture",
    "",
    "Contents:",
    "- bin/: Windows ARM64 protobuf DLLs and tools",
    "- lib/: import libraries and CMake package files",
    "- include/: protobuf C++ headers and bundled .proto files",
    "",
    "Consumer note: define PROTOBUF_USE_DLLS when compiling code that links against these DLLs."
)
Set-Content -Path (Join-Path $PackageDir "BUILDINFO.txt") -Value $BuildInfo -Encoding UTF8

$ManifestLines = Get-ChildItem -LiteralPath $PackageDir -Recurse -File |
    Sort-Object FullName |
    ForEach-Object {
        $RelativePath = [System.IO.Path]::GetRelativePath($PackageDir, $_.FullName).Replace("\", "/")
        "$RelativePath`t$($_.Length)"
    }
Set-Content -Path (Join-Path $PackageDir "MANIFEST.txt") -Value $ManifestLines -Encoding UTF8

Compress-Archive -Path (Join-Path $PackageDir "*") -DestinationPath $ZipPath -Force
$ZipHash = (Get-FileHash -LiteralPath $ZipPath -Algorithm SHA256).Hash.ToLowerInvariant()
$ZipName = Split-Path -Path $ZipPath -Leaf
Set-Content -Path $Sha256Path -Value "$ZipHash  $ZipName" -Encoding ASCII

Write-Host "Created $ZipPath"
Write-Host "Created $Sha256Path"

if (-not [string]::IsNullOrWhiteSpace($env:GITHUB_OUTPUT)) {
    Add-Content -Path $env:GITHUB_OUTPUT -Value "artifact_name=$PackageName"
    Add-Content -Path $env:GITHUB_OUTPUT -Value "zip_path=$ZipPath"
    Add-Content -Path $env:GITHUB_OUTPUT -Value "sha256_path=$Sha256Path"
}
