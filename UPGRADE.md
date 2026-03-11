# CEF Version Upgrade Guide

This document describes the complete process for upgrading the CEF (Chromium Embedded Framework) version used in this repository.

## Prerequisites

- .NET 8.0 SDK
- Git
- For building CEF redistribution packages:
  - `curl` and `tar` with bzip2 support
  - `strip` (binutils) — for stripping debug symbols from Linux binaries
  - `nuget.exe` (or Mono on Linux/macOS)
- For running the interop generator:
  - Python 3.x

## Version Configuration

All CEF version information is centralized in a single file:

**[cef-version.json](cef-version.json)**

```json
{
    "cef_version": "144.0.13",
    "cef_build_version": "144.0.13+g9f739aa+chromium-144.0.7559.133",
    "chromium_version": "144.0.7559.133",
    "cefglue_version": "144.7559.133",
    "cef_git_hash": "g9f739aa"
}
```

This file is consumed by:

| Consumer | How it reads the version |
|----------|------------------------|
| `CefGlue/Directory.Build.props` | Via `CefVersion.props` MSBuild import (regex parsing) |
| `build-local-packages.ps1` | PowerShell `ConvertFrom-Json` |
| `cef.redist.linux/cef.redist.linux/make_cefredist.sh` | `grep` + `sed` |
| `cef.redist.osx/cef.redist.osx/make_cefredist.sh` | `grep` + `sed` |
| `.github/workflows/build-cef-packages.yml` | Hardcoded env vars (must be updated manually) |

## Step-by-Step Upgrade Process

### Step 1: Determine the New CEF Version

1. Visit [https://cef-builds.spotifycdn.com/index.html](https://cef-builds.spotifycdn.com/index.html)
2. Find the desired CEF release (e.g., "Current Stable Build")
3. Note the full build version string, e.g.:
   ```
   144.0.13+g9f739aa+chromium-144.0.7559.133
   ```
4. Extract the components:
   - **CEF Version**: `144.0.13`
   - **Git Hash**: `g9f739aa`
   - **Chromium Version**: `144.0.7559.133`
   - **CefGlue Version**: `{CEF_MAJOR}.{CHROME_BUILD}.{CHROME_PATCH}` → `144.7559.133`

### Step 2: Update `cef-version.json`

Edit the file at the repository root:

```json
{
    "cef_version": "<NEW_CEF_VERSION>",
    "cef_build_version": "<FULL_BUILD_STRING>",
    "chromium_version": "<CHROMIUM_VERSION>",
    "cefglue_version": "<CEFGLUE_VERSION>",
    "cef_git_hash": "<GIT_HASH>"
}
```

This single change propagates to:
- `CefGlue/Directory.Build.props` (via `CefVersion.props` import)
- `build-local-packages.ps1`
- `cef.redist.linux/cef.redist.linux/make_cefredist.sh`
- `cef.redist.osx/cef.redist.osx/make_cefredist.sh`

### Step 3: Update GitHub Actions Workflow

The GitHub Actions workflow at `.github/workflows/build-cef-packages.yml` has its own environment variables that must be updated manually:

```yaml
env:
    CEF_VERSION: "<NEW_CEF_VERSION>"
    CEF_BUILD_VERSION: "<FULL_BUILD_STRING>"
```

Also update branch references if applicable (e.g., `cef143` → `cef144`).

### Step 4: Update `temp-pack.csproj` (if used)

Update the version in `cef.redist.osx/cef.redist.osx/temp-pack.csproj`:

```xml
<NuspecProperties>id=osx.arm64;version=<NEW_CEF_VERSION></NuspecProperties>
```

### Step 5: Download New CEF C API Headers

The CefGlue interop layer is generated from CEF's C API headers. Download the new headers:

1. Go to [https://cef-builds.spotifycdn.com/index.html](https://cef-builds.spotifycdn.com/index.html)
2. Download the **minimal** distribution for any platform (the headers are the same across platforms)
3. Extract the archive
4. Copy the `include/` directory contents to `CefGlue/CefGlue.Interop.Gen/include/`

```bash
# Example for Linux x64
CEF_BUILD_VERSION="144.0.13+g9f739aa+chromium-144.0.7559.133"
ENCODED_VERSION=$(echo "$CEF_BUILD_VERSION" | sed 's/+/%2B/g')
curl -o cef.tar.bz2 "https://cef-builds.spotifycdn.com/cef_binary_${ENCODED_VERSION}_linux64_minimal.tar.bz2"
mkdir -p cef_extract && tar -jxf cef.tar.bz2 -C cef_extract
cp -r cef_extract/*/include/* CefGlue/CefGlue.Interop.Gen/include/
```

### Step 6: Regenerate Interop Bindings

Run the interop generator to update the C# bindings from the new headers:

```bash
cd CefGlue/CefGlue.Interop.Gen
python3 -B cefglue_interop_gen.py --cpp-header-dir include --cefglue-dir ../CefGlue/ --no-backup
```

This updates:
- `CefGlue/CefGlue/Interop/version.g.cs` — CEF version constants and API hashes
- `CefGlue/CefGlue/Classes.g/` — Auto-generated CEF class wrappers
- `CefGlue/CefGlue/Enums/` — CEF enum definitions (if changed)
- `CefGlue/CefGlue/Structs/` — CEF struct definitions (if changed)

### Step 7: Handle API Breaking Changes

After regenerating interop bindings, the build may fail due to CEF API changes:

1. **Build the solution** to identify compilation errors:
   ```bash
   cd CefGlue
   dotnet build Xilium.CefGlue.sln -c Release -p:Platform=x64
   ```

2. **Review CEF release notes** for breaking changes:
   - Check the [CEF changelog](https://bitbucket.org/nickhutchinson/chromiumembedded/wiki/BranchesAndBuilding)
   - Review removed/changed/added APIs

3. **Fix compilation errors** in:
   - `CefGlue/CefGlue/Classes.Handlers/` — Handler implementations
   - `CefGlue/CefGlue/Classes.Proxies/` — Proxy class implementations
   - `CefGlue/CefGlue/Wrapper/` — Wrapper classes
   - `CefGlue/CefGlue.Common/` — Common browser adapter code
   - `CefGlue/CefGlue.Avalonia/` — Avalonia-specific code
   - `CefGlue/CefGlue.WPF/` — WPF-specific code

### Step 8: Build CEF Redistribution Packages

Build the platform-specific CEF binary NuGet packages:

#### Option A: Using the build script (recommended)

```bash
# PowerShell (works on Windows, macOS, Linux with PowerShell Core)
./build-local-packages.ps1
```

#### Option B: Manual build

**Linux packages:**
```bash
cd cef.redist.linux/cef.redist.linux

# Build x64
./make_cefredist.sh linux64

# Build ARM64
./make_cefredist.sh linuxarm64
```

**macOS packages:**
```bash
cd cef.redist.osx/cef.redist.osx

# Build x64
./make_cefredist.sh osx64

# Build ARM64
./make_cefredist.sh osx.arm64
```

**Pack NuGet packages:**
```bash
# Linux
nuget.exe pack cef.redist.linux.nuspec -Properties "version=<CEF_VERSION>;id=linux64"
nuget.exe pack cef.redist.linux.nuspec -Properties "version=<CEF_VERSION>;id=linuxarm64"

# macOS
nuget.exe pack cef.redist.osx.nuspec -Properties "version=<CEF_VERSION>;id=osx64"
nuget.exe pack cef.redist.osx.nuspec -Properties "version=<CEF_VERSION>;id=osx.arm64"
```

Packages are output to the `LocalPackages/` directory, which is configured as a NuGet source in `CefGlue/Nuget.config`.

### Step 9: Clean Up Old Build Artifacts

Remove cached downloads and extracted binaries from previous versions:

```bash
# Linux packages
rm -rf cef.redist.linux/cef.redist.linux/tmp-*
rm -rf cef.redist.linux/cef.redist.linux/package-*

# macOS packages
rm -rf cef.redist.osx/cef.redist.osx/tmp-*
rm -rf cef.redist.osx/cef.redist.osx/package-*

# Old NuGet packages
rm -f LocalPackages/cef.redist.*.nupkg
```

### Step 10: Build and Test the Full Solution

```bash
cd CefGlue

# Restore packages (picks up new CEF redist packages from LocalPackages)
dotnet restore Xilium.CefGlue.sln -p:Platform=x64

# Build
dotnet build Xilium.CefGlue.sln -c Release -p:Platform=x64

# Run tests
dotnet test CefGlue.Tests/CefGlue.Tests.csproj -c Release -p:Platform=x64

# Run demo to verify runtime behavior
dotnet run --project CefGlue.Demo.Avalonia -c Release -p:Platform=x64
```

### Step 11: Update Documentation

1. Update `README.md`:
   - Title and description with new CEF version
   - Version table
   - Any new platform support or known issues

2. Commit all changes:
   ```bash
   git add -A
   git commit -m "Upgrade CEF to <NEW_VERSION>"
   ```

## Version Mapping Reference

The version numbers follow this pattern:

| Component | Format | Example |
|-----------|--------|---------|
| CEF Version | `MAJOR.MINOR.PATCH` | `144.0.13` |
| CEF Build Version | `CEF_VERSION+gHASH+chromium-CHROME_VERSION` | `144.0.13+g9f739aa+chromium-144.0.7559.133` |
| Chromium Version | `MAJOR.MINOR.BUILD.PATCH` | `144.0.7559.133` |
| CefGlue Version | `CEF_MAJOR.CHROME_BUILD.CHROME_PATCH` | `144.7559.133` |

## Files Modified During an Upgrade

| File | What changes | Auto/Manual |
|------|-------------|-------------|
| `cef-version.json` | All version numbers | **Manual** (single source of truth) |
| `.github/workflows/build-cef-packages.yml` | `CEF_VERSION` and `CEF_BUILD_VERSION` env vars, branch names | **Manual** |
| `cef.redist.osx/cef.redist.osx/temp-pack.csproj` | NuspecProperties version | **Manual** |
| `CefGlue/Directory.Build.props` | Version properties | **Auto** (reads from `cef-version.json` via `CefVersion.props`) |
| `cef.redist.linux/cef.redist.linux/make_cefredist.sh` | Download URL | **Auto** (reads from `cef-version.json`) |
| `cef.redist.osx/cef.redist.osx/make_cefredist.sh` | Download URL | **Auto** (reads from `cef-version.json`) |
| `build-local-packages.ps1` | `$CefVersion` variable | **Auto** (reads from `cef-version.json`) |
| `CefGlue/CefGlue/Interop/version.g.cs` | CEF version constants, API hashes | **Auto** (regenerated by `make_interop.py`) |
| `CefGlue/CefGlue.Interop.Gen/include/` | CEF C API headers | **Manual** (download from CEF builds) |
| `CefGlue/CefGlue/Classes.g/` | Generated interop classes | **Auto** (regenerated by `make_interop.py`) |
| `README.md` | Version references, release notes | **Manual** |

## Troubleshooting

### Build fails after interop regeneration

CEF may have added, removed, or changed API methods. Check:
- New abstract methods on handler classes that need implementation
- Changed method signatures in proxy classes
- New enum values or removed constants

### NuGet package not found during restore

Ensure:
1. `LocalPackages/` contains the `.nupkg` files for the new version
2. `CefGlue/Nuget.config` lists `LocalPackages` as a source
3. Run `dotnet nuget locals all --clear` to clear the NuGet cache

### CEF binary download fails

1. Verify the build version string is correct on [cef-builds.spotifycdn.com](https://cef-builds.spotifycdn.com/index.html)
2. Check that `+` characters are properly URL-encoded as `%2B` in download URLs
3. Try downloading manually to verify the URL works

### API hash mismatch at runtime

If you get an error about CEF API hash mismatch:
1. Ensure `version.g.cs` was regenerated with the correct CEF headers
2. Verify the CEF binaries match the version in `cef-version.json`
3. Clean and rebuild: `dotnet clean && dotnet build`

### Linux ARM64 issues

See [CefGlue/LINUX.md](CefGlue/LINUX.md) for ARM64-specific workarounds related to TLS (Thread Local Storage) limitations.
