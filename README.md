# CefGlue - CEF 144.0.13 Fork

This repository contains a fork of [CefGlue](https://github.com/OutSystems/CefGlue) updated to **CEF version 144.0.13** (Chromium 144.0.7559.133), along with the necessary CEF redistribution packages for Linux and macOS.

## Overview

CefGlue is a .NET binding for The Chromium Embedded Framework (CEF). It allows you to embed Chromium in .NET applications and provides both **Avalonia** and **WPF** web browser control implementations.

### Why This Fork?

At the time of this fork, the official NuGet packages for the following CEF redistributables were not yet available for version 144.0.13:

- `cef.redist.linux64`
- `cef.redist.linuxarm64`
- `cef.redist.osx64`
- `cef.redist.osx.arm64`

To work around this, the source repositories for these packages have been included directly in this workspace, allowing you to build the NuGet packages locally if needed.

## Repository Structure

```
├── cef-version.json            # Central CEF version configuration (single source of truth)
├── CefVersion.props            # MSBuild import for CEF version properties
├── CefGlue/                    # Main CefGlue .NET bindings and demo projects
│   ├── CefGlue/                # Core CefGlue library (.NET wrapper for CEF)
│   ├── CefGlue.Avalonia/       # Avalonia browser control implementation
│   ├── CefGlue.WPF/            # WPF browser control implementation
│   ├── CefGlue.Common/         # Shared browser adapter code
│   ├── CefGlue.Common.Shared/  # Shared utilities and serialization
│   ├── CefGlue.BrowserProcess/ # Browser subprocess executable
│   ├── CefGlue.Demo.Avalonia/  # Avalonia demo application
│   ├── CefGlue.Demo.WPF/       # WPF demo application
│   ├── CefGlue.Tests/          # Unit tests
│   └── Nuget/                  # NuGet packaging configuration
│
├── cef.redist.linux/           # Linux CEF redistribution package source
│   └── cef.redist.linux/
│       ├── make_cefredist.sh   # Script to download and package CEF binaries
│       ├── cef.redist.linux.nuspec
│       └── build/              # MSBuild props files
│
└── cef.redist.osx/             # macOS CEF redistribution package source
    └── cef.redist.osx/
        ├── make_cefredist.sh   # Script to download and package CEF binaries
        ├── cef.redist.osx.nuspec
        └── build/              # MSBuild props files
```

## Version Information

| Component | Version |
|-----------|---------|
| CEF | 144.0.13 |
| Chromium | 144.0.7559.133 |
| CefGlue | 144.7559.133 |
| Target Framework | .NET 8.0 |
| Avalonia | 11.0.9 |

## Supported Platforms

| OS      | x64 | ARM64 | WPF | Avalonia |
|---------|-----|-------|-----|----------|
| Windows | ✔️  | ✔️    | ✔️  | ✔️      |
| macOS   | ✔️  | ✔️    | ❌  | ✔️      |
| Linux   | ✔️  | 🔘    | ❌  | ✔️      |

✔️ Supported  
❌ Not supported  
🔘 Works with issues (see Linux ARM64 notes below)

## Getting Started

### Prerequisites

- .NET 8.0 SDK
- Visual Studio 2022 or VS Code with C# extension
- For Linux/macOS CEF package building:
  - `curl` or `aria2c`
  - `tar` with bzip2 support
  - `strip` (binutils)
  - `nuget.exe` (can use with Wine on Linux)

### Building the Solution

1. Open `CefGlue/Xilium.CefGlue.sln` in Visual Studio or your preferred IDE
2. Select the target platform (x64 or ARM64)
3. Build the solution

### Running the Demo Applications

**WPF Demo (Windows only):**
```powershell
cd CefGlue/CefGlue.Demo.WPF
dotnet run -c Release
```

**Avalonia Demo (Cross-platform):**
```bash
cd CefGlue/CefGlue.Demo.Avalonia
dotnet run -c Release
```

## Building CEF Redistribution Packages

If you need to build the Linux or macOS CEF redistribution NuGet packages locally:

### Linux

```bash
cd cef.redist.linux/cef.redist.linux

# For x64
./make_cefredist.sh linux64
nuget.exe pack cef.redist.linux.nuspec -P version=144.0.13 -P id=linux64

# For ARM64
./make_cefredist.sh linuxarm64
nuget.exe pack cef.redist.linux.nuspec -P version=144.0.13 -P id=linuxarm64
```

### macOS

```bash
cd cef.redist.osx/cef.redist.osx

# For x64
./make_cefredist.sh osx64
nuget.exe pack cef.redist.osx.nuspec -P version=144.0.13 -P id=osx64

# For ARM64
./make_cefredist.sh osx.arm64
nuget.exe pack cef.redist.osx.nuspec -P version=144.0.13 -P id=osx.arm64
```

## Linux ARM64 Notes

There are known issues with dynamic loading of CEF on ARM64 Linux due to TLS (Thread Local Storage) limitations. Workarounds include:

1. **Using `LD_PRELOAD`:**
   ```bash
   LD_PRELOAD=/path/to/libHarfBuzzSharp.so:/path/to/libcef.so ./YourApplication
   ```

2. **Patching ELF files:**
   ```bash
   patchelf --add-needed libHarfBuzzSharp.so --add-needed libcef.so path/to/YourApplication
   patchelf --add-needed libcef.so path/to/Xilium.CefGlue.BrowserProcess
   ```

See [CefGlue/LINUX.md](CefGlue/LINUX.md) for more details.

## Building Local Packages (Windows with WSL)

A PowerShell script is provided to build the CEF redistribution packages locally using WSL:

```powershell
# Run the build script
.\build-local-packages.ps1
```

The script will:
1. Download CEF binaries from Spotify's CDN (~375MB per architecture)
2. Strip debug symbols from the binaries
3. Create NuGet packages in the `LocalPackages` folder

The solution is configured to use `LocalPackages` as a NuGet source for `cef.redist.*` packages.

**Requirements:**
- WSL with Ubuntu or similar Linux distribution
- `curl`, `tar`, and `strip` (binutils) installed in WSL
- `nuget.exe` (included in repo or in PATH)

## Related Repositories

- [OutSystems/CefGlue](https://github.com/OutSystems/CefGlue) - Upstream CefGlue repository
- [OutSystems/cef.redist.linux](https://github.com/OutSystems/cef.redist.linux) - Linux CEF redistribution
- [OutSystems/cef.redist.osx](https://github.com/OutSystems/cef.redist.osx) - macOS CEF redistribution
- [Chromium Embedded Framework](https://bitbucket.org/chromiumembedded/cef) - CEF source
- [CEF Builds](https://cef-builds.spotifycdn.com/index.html) - Official CEF binary distributions

## License

- CefGlue is licensed under the MIT License
- CEF is licensed under the BSD License

## Acknowledgments

- Original CefGlue by [XiliumHQ](https://github.com/xiliumhq)
- Maintained by [OutSystems](https://github.com/OutSystems)
- The Chromium Embedded Framework Authors
