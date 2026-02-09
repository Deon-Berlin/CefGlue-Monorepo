# Build CEF Redistribution Packages Locally
# This script uses WSL to run the bash scripts and creates NuGet packages

$ErrorActionPreference = "Stop"
$ScriptRoot = $PSScriptRoot
$LocalPackagesDir = Join-Path $ScriptRoot "LocalPackages"
# Read CEF version from central config
$CefVersionConfig = Get-Content (Join-Path $ScriptRoot "cef-version.json") | ConvertFrom-Json
$CefVersion = $CefVersionConfig.cef_version

# Detect OS - PowerShell Core has $IsWindows, $IsMacOS, $IsLinux
# For Windows PowerShell 5.1, these don't exist, so we default to Windows
$IsRunningOnWindows = if ($null -ne $IsWindows) { $IsWindows } else { $true }
$IsRunningOnMacOS = if ($null -ne $IsMacOS) { $IsMacOS } else { $false }
$IsRunningOnLinux = if ($null -ne $IsLinux) { $IsLinux } else { $false }

# Ensure LocalPackages directory exists
if (-not (Test-Path $LocalPackagesDir)) {
	New-Item -ItemType Directory -Path $LocalPackagesDir | Out-Null
}

Write-Host "======================================" -ForegroundColor Cyan
Write-Host "Building CEF Redistribution Packages" -ForegroundColor Cyan
Write-Host "CEF Version: $CefVersion" -ForegroundColor Cyan
Write-Host "Platform: $(if ($IsRunningOnWindows) {'Windows'} elseif ($IsRunningOnMacOS) {'macOS'} else {'Linux'})" -ForegroundColor Cyan
Write-Host "======================================" -ForegroundColor Cyan

# Convert Windows path to WSL path (only needed on Windows)
function Get-WslPath {
	param([string]$WindowsPath)
	$WindowsPath = $WindowsPath -replace '\\', '/'
	if ($WindowsPath -match '^([A-Za-z]):(.*)$') {
		return "/mnt/$($Matches[1].ToLower())$($Matches[2])"
	}
	return $WindowsPath
}

# Function to build a package
function Build-CefPackage {
	param(
		[string]$Platform,      # linux or osx
		[string]$Arch,          # linux64, linuxarm64, osx64, osx.arm64
		[string]$PackageId      # Package ID suffix
	)
    
	$PackageDir = Join-Path $ScriptRoot "cef.redist.$Platform" "cef.redist.$Platform"
    
	Write-Host "`n----------------------------------------" -ForegroundColor Yellow
	Write-Host "Building cef.redist.$PackageId" -ForegroundColor Yellow
	Write-Host "----------------------------------------" -ForegroundColor Yellow
    
	# Run the make script - use WSL on Windows, native bash on macOS/Linux
	Write-Host "Running make_cefredist.sh $Arch..." -ForegroundColor Gray
	
	if ($IsRunningOnWindows) {
		# On Windows, use WSL
		$WslPackageDir = Get-WslPath $PackageDir
		wsl bash -c "cd '$WslPackageDir' && sed -i 's/\r$//' make_cefredist.sh && chmod +x make_cefredist.sh && ./make_cefredist.sh $Arch"
	} else {
		# On macOS/Linux, run bash directly
		Push-Location $PackageDir
		chmod +x make_cefredist.sh
		bash ./make_cefredist.sh $Arch
		Pop-Location
	}
    
	if ($LASTEXITCODE -ne 0) {
		Write-Host "Warning: make_cefredist.sh returned non-zero exit code for $Arch" -ForegroundColor Yellow
	}
    
	# Pack the NuGet package
	Write-Host "Creating NuGet package..." -ForegroundColor Gray
	$NuspecFile = Join-Path $PackageDir "cef.redist.$Platform.nuspec"
    
	# Use dotnet pack alternative or nuget.exe
	# First try with local nuget.exe, then PATH, then WSL
	$LocalNuget = Join-Path $ScriptRoot "nuget.exe"
	$NugetExe = if (Test-Path $LocalNuget) { $LocalNuget } else { Get-Command nuget.exe -ErrorAction SilentlyContinue }
    
	if ($NugetExe) {
		Push-Location $PackageDir
		& $NugetExe pack "cef.redist.$Platform.nuspec" -Properties "version=$CefVersion;id=$PackageId" -OutputDirectory $LocalPackagesDir
		Pop-Location
	}
 else {
		# Try using dotnet nuget or WSL with nuget
		Write-Host "nuget.exe not found in PATH. Trying WSL..." -ForegroundColor Yellow
		
		if ($IsRunningOnWindows) {
			$WslLocalPackages = Get-WslPath $LocalPackagesDir
			wsl bash -c "cd '$WslPackageDir' && nuget pack cef.redist.$Platform.nuspec -Properties 'version=$CefVersion;id=$PackageId' -OutputDirectory '$WslLocalPackages'" 2>$null
		} else {
			Push-Location $PackageDir
			nuget pack "cef.redist.$Platform.nuspec" -Properties "version=$CefVersion;id=$PackageId" -OutputDirectory $LocalPackagesDir 2>$null
			Pop-Location
		}
        
		if ($LASTEXITCODE -ne 0) {
			Write-Host "Could not create NuGet package. Please install nuget.exe or run manually." -ForegroundColor Red
			Write-Host "Manual command: nuget.exe pack cef.redist.$Platform.nuspec -Properties `"version=$CefVersion;id=$PackageId`" -OutputDirectory `"$LocalPackagesDir`"" -ForegroundColor Gray
		}
	}
}

Write-Host "`n`nWhich packages would you like to build?" -ForegroundColor Cyan
Write-Host "1. All packages (linux64, linuxarm64, osx64, osx.arm64)"
Write-Host "2. Linux only (linux64, linuxarm64)"
Write-Host "3. macOS only (osx64, osx.arm64)"
Write-Host "4. x64 only (linux64, osx64)"
Write-Host "5. ARM64 only (linuxarm64, osx.arm64)"
Write-Host "6. Single package (specify)"
Write-Host ""

$Choice = Read-Host "Enter choice (1-6)"

switch ($Choice) {
	"1" {
		Build-CefPackage -Platform "linux" -Arch "linux64" -PackageId "linux64"
		Build-CefPackage -Platform "linux" -Arch "linuxarm64" -PackageId "linuxarm64"
		Build-CefPackage -Platform "osx" -Arch "osx64" -PackageId "osx64"
		Build-CefPackage -Platform "osx" -Arch "osx.arm64" -PackageId "osx.arm64"
	}
	"2" {
		Build-CefPackage -Platform "linux" -Arch "linux64" -PackageId "linux64"
		Build-CefPackage -Platform "linux" -Arch "linuxarm64" -PackageId "linuxarm64"
	}
	"3" {
		Build-CefPackage -Platform "osx" -Arch "osx64" -PackageId "osx64"
		Build-CefPackage -Platform "osx" -Arch "osx.arm64" -PackageId "osx.arm64"
	}
	"4" {
		Build-CefPackage -Platform "linux" -Arch "linux64" -PackageId "linux64"
		Build-CefPackage -Platform "osx" -Arch "osx64" -PackageId "osx64"
	}
	"5" {
		Build-CefPackage -Platform "linux" -Arch "linuxarm64" -PackageId "linuxarm64"
		Build-CefPackage -Platform "osx" -Arch "osx.arm64" -PackageId "osx.arm64"
	}
	"6" {
		Write-Host "Available packages: linux64, linuxarm64, osx64, osx.arm64"
		$Pkg = Read-Host "Enter package name"
		if ($Pkg -match "linux") {
			Build-CefPackage -Platform "linux" -Arch $Pkg -PackageId $Pkg
		}
		else {
			Build-CefPackage -Platform "osx" -Arch $Pkg -PackageId $Pkg
		}
	}
	default {
		Write-Host "Invalid choice" -ForegroundColor Red
		exit 1
	}
}

Write-Host "`n======================================" -ForegroundColor Green
Write-Host "Build Complete!" -ForegroundColor Green
Write-Host "Packages are in: $LocalPackagesDir" -ForegroundColor Green
Write-Host "======================================" -ForegroundColor Green

# List created packages
Write-Host "`nCreated packages:" -ForegroundColor Cyan
Get-ChildItem $LocalPackagesDir -Filter "cef.redist.*.nupkg" | ForEach-Object {
	Write-Host "  - $($_.Name)" -ForegroundColor Gray
}
