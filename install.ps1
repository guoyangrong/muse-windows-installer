#requires -Version 5.1
<#
  Muse from Meta · Windows 一键安装（旁加载微软商店官方签名包）
  用法（发给 AI 助手 / 手动都行）：
    powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://cdn.jsdelivr.net/gh/guoyangrong/muse-windows-installer@main/install.ps1 | iex"
  同目录下如果有 Muse.msixbundle，则直接用本地包安装（离线模式）。
  正常使用不需要参数。测试参数：-VerifyOnly  -NoLaunch  -LocalDir <dir>
#>
param(
  [string]$LocalDir,
  [switch]$VerifyOnly,
  [switch]$NoLaunch
)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$ProgressPreference = 'SilentlyContinue'

$Repo         = 'guoyangrong/muse-windows-installer'
$AssetBundle  = 'Muse.msixbundle'
$AssetRuntime = 'WindowsAppRuntime-2.7.2-x64.msix'
$AssetSums    = 'SHA256SUMS.txt'

function Say([string]$m, [string]$c = 'Gray') { Write-Host ('==> ' + $m) -ForegroundColor $c }
function Fail([string]$reason, [string]$msg) {
  Write-Host ('MUSE_INSTALL_FAILED reason=' + $reason) -ForegroundColor Red
  if ($msg) { Write-Host $msg -ForegroundColor Red }
  exit 1
}

Say 'Muse from Meta 一键安装 (官方签名包旁加载)' 'Cyan'

# 1) 系统检查
$osv = [Environment]::OSVersion.Version
if ($osv.Build -lt 19041) { Fail ('os_too_old_' + $osv.Build) '需要 Windows 10 19041 或更高版本（Windows 11 均可）。' }
$procArch = $env:PROCESSOR_ARCHITECTURE
$isArm = ($procArch -eq 'ARM64')
Say ('系统 Windows build ' + $osv.Build + ' / ' + $procArch)

# 2) 已安装？
$inst = Get-AppxPackage -Name 'Facebook.Muse' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($inst -and $inst.Status -eq 'Ok') {
  Say ('已安装 Muse ' + $inst.Version + ' (' + $inst.Architecture + ')，无需重装。') 'Green'
  Write-Host ('MUSE_ALREADY_INSTALLED version=' + $inst.Version)
  if (-not $NoLaunch) {
    Start-Process 'explorer.exe' -ArgumentList ('shell:AppsFolder\' + $inst.PackageFamilyName + '!App')
    Say '已尝试启动 Muse。窗口没弹出就看右下角托盘（可能在 ^ 里）的 Muse 图标。'
  }
  exit 0
}

# 3) 找本地包；没有就下载
if (-not $LocalDir) {
  if ($PSScriptRoot) { $LocalDir = $PSScriptRoot }
}
$localBundle = $null
if ($LocalDir) {
  $cand = Get-ChildItem -Path $LocalDir -Filter '*Muse*.msixbundle' -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
  if ($cand) { $localBundle = $cand.FullName }
}

$work = $null
function Get-Asset([string]$name, [string]$dest) {
  $bases = @()
  $bases += ('https://github.com/' + $Repo + '/releases/latest/download')
  $bases += ('https://gh-proxy.com/https://github.com/' + $Repo + '/releases/latest/download')
  $bases += ('https://ghproxy.net/https://github.com/' + $Repo + '/releases/latest/download')
  $bases += ('https://ghfast.top/https://github.com/' + $Repo + '/releases/latest/download')
  foreach ($b in $bases) {
    try {
      Say ('下载 ' + $name + ' <- ' + $b)
      Invoke-WebRequest -Uri ($b + '/' + $name) -OutFile $dest -UseBasicParsing -TimeoutSec 900
      if ((Test-Path $dest) -and ((Get-Item $dest).Length -gt 0)) { return }
    } catch {
      Say ('  该源失败: ' + $_.Exception.Message) 'Yellow'
      if (Test-Path $dest) { [IO.File]::Delete($dest) }
    }
  }
  throw ('所有下载源都失败: ' + $name)
}

$sumsPath = $null; $bundlePath = $null; $runtimePath = $null
if ($localBundle) {
  Say ('使用本地安装包: ' + $localBundle)
  $bundlePath = $localBundle
  $s = Join-Path $LocalDir $AssetSums
  if (Test-Path $s) { $sumsPath = $s }
} else {
  $work = Join-Path $env:TEMP ('MuseInstall_' + [Guid]::NewGuid().ToString('N').Substring(0,8))
  New-Item -ItemType Directory -Force -Path $work | Out-Null
  Say ('临时目录: ' + $work)
  try {
    $sumsPath = Join-Path $work $AssetSums
    Get-Asset $AssetSums $sumsPath
    $bundlePath = Join-Path $work $AssetBundle
    Get-Asset $AssetBundle $bundlePath
    if (-not $isArm) {
      $runtimePath = Join-Path $work $AssetRuntime
      try { Get-Asset $AssetRuntime $runtimePath } catch { Say ('未取到运行库（可选）: ' + $_.Exception.Message) 'Yellow'; $runtimePath = $null }
    }
  } catch {
    Fail 'download_failed' ('下载安装包失败: ' + $_.Exception.Message + ' —— 可挂代理后重跑，或在浏览器打开 https://github.com/' + $Repo + '/releases/latest 下载 4 个文件后右键 install.ps1 运行')
  }
}

# 4) SHA256 校验
if ($sumsPath) {
  $sumLine = Get-Content $sumsPath -Encoding UTF8 | Where-Object { $_ -match [regex]::Escape([IO.Path]::GetFileName($bundlePath)) } | Select-Object -First 1
  if (-not $sumLine -and $bundlePath -ne $AssetBundle) { $sumLine = Get-Content $sumsPath -Encoding UTF8 | Where-Object { $_ -match [regex]::Escape($AssetBundle) } | Select-Object -First 1 }
  if ($sumLine) {
    $expected = ($sumLine -split '\s+')[0].Trim().ToLower()
    $actual = (Get-FileHash $bundlePath -Algorithm SHA256).Hash.ToLower()
    if ($actual -ne $expected) { Fail 'sha256_mismatch' ('安装包校验失败。期望 ' + $expected + ' 实际 ' + $actual + '（文件损坏或被篡改，请重新下载）') }
    Say ('SHA256 校验通过: ' + $actual) 'Green'
    Write-Host ('MUSE_VERIFY_OK sha256=' + $actual)
  }
}
if ($VerifyOnly) { Say 'VerifyOnly: 停在安装前。'; exit 0 }

# 5) 依赖 Microsoft.WindowsAppRuntime.2 >= 2.5.1.0
$needArch = 'X64'
if ($isArm) { $needArch = 'Arm64' }
$dep = Get-AppxPackage -Name 'Microsoft.WindowsAppRuntime.2' -ErrorAction SilentlyContinue | Where-Object { $_.Architecture -eq $needArch -and [version]$_.Version -ge [version]'2.5.1.0' }
if ($dep) {
  Say ('依赖已满足: WindowsAppRuntime.2 ' + $dep.Version)
} elseif ($runtimePath -and (Test-Path $runtimePath)) {
  Say ('安装依赖 ' + $AssetRuntime)
  try { Add-AppxPackage -Path $runtimePath } catch { Say ('依赖安装警告: ' + $_.Exception.Message) 'Yellow' }
} else {
  Say '缺少 WindowsAppRuntime.2 依赖且没有可装的包，安装可能失败。' 'Yellow'
}

# 6) 安装主包
Say ('安装 ' + [IO.Path]::GetFileName($bundlePath) + ' ...')
try {
  Add-AppxPackage -Path $bundlePath -ForceApplicationShutdown
} catch {
  Fail 'add_appx_failed' ('Add-AppxPackage 失败: ' + $_.Exception.Message + ' —— 可先卸载旧版: Get-AppxPackage Facebook.Muse | Remove-AppxPackage')
}
$inst = Get-AppxPackage -Name 'Facebook.Muse' -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $inst) { Fail 'not_registered' '安装后未查询到 Facebook.Muse' }
if ($inst.Status -ne 'Ok') { Fail ('status_' + $inst.Status) '安装状态异常' }
Say ('安装成功: ' + $inst.Name + ' ' + $inst.Version + ' ' + $inst.Architecture + ' status=' + $inst.Status) 'Green'
Write-Host ('MUSE_INSTALL_OK version=' + $inst.Version)

# 7) 启动
if (-not $NoLaunch) {
  Start-Process 'explorer.exe' -ArgumentList ('shell:AppsFolder\' + $inst.PackageFamilyName + '!App')
  Say '已启动 Muse。' 'Cyan'
}
Say '提示1: 窗口没弹出 -> 看右下角托盘（可能在 ^ 里）点 Muse 图标。'
Say '提示2: 英文界面 -> Settings -> General -> Language -> 中文(简体)。'
Say '提示3: 首次使用需登录 Meta 账号，网络需能访问 Meta 服务。'
exit 0
