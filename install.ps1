#requires -Version 5.1
<#
  Muse from Meta - Windows installer (sideloads the official Meta-signed Store package)
  Usage (send this line to an AI assistant, or paste into PowerShell):
    powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://cdn.jsdelivr.net/gh/guoyangrong/muse-windows-installer@main/install.ps1 | iex"
  If Muse.msixbundle sits next to this script, the local file is used (offline mode).
  Test switches: -LocalDir <dir>  -VerifyOnly  -NoLaunch
#>
param(
  [string]$LocalDir,
  [switch]$VerifyOnly,
  [switch]$NoLaunch
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$Repo         = 'guoyangrong/muse-windows-installer'
$AssetBundle  = 'Muse.msixbundle'
$AssetRuntime = 'WindowsAppRuntime-2.7.2-x64.msix'
$AssetSums    = 'SHA256SUMS.txt'

function Say([string]$m) { Write-Host ('==> ' + $m) }
function Fail([string]$reason, [string]$msg) {
  Write-Host ('MUSE_INSTALL_FAILED reason=' + $reason)
  if ($msg) { Write-Host $msg }
  exit 1
}

Say 'Muse from Meta installer (official signed package sideload)'

# 1) system check
$osv = [Environment]::OSVersion.Version
if ($osv.Build -lt 19041) { Fail ('os_too_old_' + $osv.Build) 'Windows 10 19041 or later is required (Windows 11 is fine).' }
$procArch = $env:PROCESSOR_ARCHITECTURE
$isArm = ($procArch -eq 'ARM64')
Say ('Windows build ' + $osv.Build + ' / ' + $procArch)

# 2) already installed?
$inst = Get-AppxPackage -Name 'Facebook.Muse' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($inst -and $inst.Status -eq 'Ok') {
  Say ('Muse ' + $inst.Version + ' (' + $inst.Architecture + ') is already installed. Nothing to do.')
  Write-Host ('MUSE_ALREADY_INSTALLED version=' + $inst.Version)
  if (-not $NoLaunch) {
    Start-Process 'explorer.exe' -ArgumentList ('shell:AppsFolder\' + $inst.PackageFamilyName + '!App')
    Say 'Launched Muse. If no window shows up, click the Muse icon in the system tray (inside ^).'
  }
  exit 0
}

# 3) local bundle or download
if (-not $LocalDir) {
  if ($PSScriptRoot) { $LocalDir = $PSScriptRoot }
}
$localBundle = $null
if ($LocalDir) {
  $cand = Get-ChildItem -Path $LocalDir -Filter '*Muse*.msixbundle' -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
  if ($cand) { $localBundle = $cand.FullName }
}

function Get-Asset([string]$name, [string]$dest) {
  $bases = @()
  $bases += ('https://github.com/' + $Repo + '/releases/latest/download')
  $bases += ('https://gh-proxy.com/https://github.com/' + $Repo + '/releases/latest/download')
  $bases += ('https://ghproxy.net/https://github.com/' + $Repo + '/releases/latest/download')
  $bases += ('https://ghfast.top/https://github.com/' + $Repo + '/releases/latest/download')
  foreach ($b in $bases) {
    try {
      Say ('Downloading ' + $name + ' <- ' + $b)
      Invoke-WebRequest -Uri ($b + '/' + $name) -OutFile $dest -UseBasicParsing -TimeoutSec 900
      if ((Test-Path $dest) -and ((Get-Item $dest).Length -gt 0)) { return }
    } catch {
      Say ('  source failed: ' + $_.Exception.Message)
      if (Test-Path $dest) { [IO.File]::Delete($dest) }
    }
  }
  throw ('all download sources failed: ' + $name)
}

$sumsPath = $null; $bundlePath = $null; $runtimePath = $null
if ($localBundle) {
  Say ('Using local package: ' + $localBundle)
  $bundlePath = $localBundle
  $s = Join-Path $LocalDir $AssetSums
  if (Test-Path $s) { $sumsPath = $s }
} else {
  $work = Join-Path $env:TEMP ('MuseInstall_' + [Guid]::NewGuid().ToString('N').Substring(0,8))
  New-Item -ItemType Directory -Force -Path $work | Out-Null
  Say ('Temp dir: ' + $work)
  try {
    $sumsPath = Join-Path $work $AssetSums
    Get-Asset $AssetSums $sumsPath
    $bundlePath = Join-Path $work $AssetBundle
    Get-Asset $AssetBundle $bundlePath
    if (-not $isArm) {
      $runtimePath = Join-Path $work $AssetRuntime
      try { Get-Asset $AssetRuntime $runtimePath } catch { Say ('runtime package not fetched (optional): ' + $_.Exception.Message); $runtimePath = $null }
    }
  } catch {
    Fail 'download_failed' ('Package download failed: ' + $_.Exception.Message + ' -- retry with a proxy, or open https://github.com/' + $Repo + '/releases/latest in a browser and run install.ps1 next to the downloaded files.')
  }
}

# 4) SHA256 verification
if ($sumsPath) {
  $sumLine = Get-Content $sumsPath -Encoding UTF8 | Where-Object { $_ -match [regex]::Escape([IO.Path]::GetFileName($bundlePath)) } | Select-Object -First 1
  if (-not $sumLine -and $bundlePath -ne $AssetBundle) { $sumLine = Get-Content $sumsPath -Encoding UTF8 | Where-Object { $_ -match [regex]::Escape($AssetBundle) } | Select-Object -First 1 }
  if ($sumLine) {
    $expected = ($sumLine -split '\s+')[0].Trim().ToLower()
    $actual = (Get-FileHash $bundlePath -Algorithm SHA256).Hash.ToLower()
    if ($actual -ne $expected) { Fail 'sha256_mismatch' ('Package verification failed. expected ' + $expected + ' got ' + $actual + ' (file corrupted or tampered, download again)') }
    Say ('SHA256 verified: ' + $actual)
    Write-Host ('MUSE_VERIFY_OK sha256=' + $actual)
  }
}
if ($VerifyOnly) { Say 'VerifyOnly: stopping before install.'; exit 0 }

# 5) dependency Microsoft.WindowsAppRuntime.2 >= 2.5.1.0
$needArch = 'X64'
if ($isArm) { $needArch = 'Arm64' }
$dep = Get-AppxPackage -Name 'Microsoft.WindowsAppRuntime.2' -ErrorAction SilentlyContinue | Where-Object { $_.Architecture -eq $needArch -and [version]$_.Version -ge [version]'2.5.1.0' }
if ($dep) {
  Say ('Dependency OK: WindowsAppRuntime.2 ' + $dep.Version)
} elseif ($runtimePath -and (Test-Path $runtimePath)) {
  Say ('Installing dependency ' + $AssetRuntime)
  try { Add-AppxPackage -Path $runtimePath } catch { Say ('dependency install warning: ' + $_.Exception.Message) }
} else {
  Say 'WindowsAppRuntime.2 dependency missing and no runtime package available; install may fail.'
}

# 6) install main package
Say ('Installing ' + [IO.Path]::GetFileName($bundlePath) + ' ...')
try {
  Add-AppxPackage -Path $bundlePath -ForceApplicationShutdown
} catch {
  Fail 'add_appx_failed' ('Add-AppxPackage failed: ' + $_.Exception.Message + ' -- try removing the old version first: Get-AppxPackage Facebook.Muse | Remove-AppxPackage')
}
$inst = Get-AppxPackage -Name 'Facebook.Muse' -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $inst) { Fail 'not_registered' 'Facebook.Muse not found after install' }
if ($inst.Status -ne 'Ok') { Fail ('status_' + $inst.Status) 'Package status is not Ok' }
Say ('Installed: ' + $inst.Name + ' ' + $inst.Version + ' ' + $inst.Architecture + ' status=' + $inst.Status)
Write-Host ('MUSE_INSTALL_OK version=' + $inst.Version)

# 7) launch
if (-not $NoLaunch) {
  Start-Process 'explorer.exe' -ArgumentList ('shell:AppsFolder\' + $inst.PackageFamilyName + '!App')
  Say 'Launched Muse.'
}
Say 'Tip 1: no window? click the Muse icon in the system tray (inside ^).'
Say 'Tip 2: English UI? Settings -> General -> Language -> Chinese (Simplified).'
Say 'Tip 3: sign in with your Meta account; network must be able to reach Meta services.'
exit 0
