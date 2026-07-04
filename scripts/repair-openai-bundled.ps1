param(
  [switch]$Apply,
  [string]$BackupRoot = (Join-Path $env:USERPROFILE 'codex-plugin-backups')
)

$ErrorActionPreference = 'Stop'

function Test-PathType {
  param([string]$Path)
  if (Test-Path -LiteralPath $Path -PathType Container) { return 'Directory' }
  if (Test-Path -LiteralPath $Path -PathType Leaf) { return 'File' }
  return 'Missing'
}

function Show-PathStatus {
  param([string[]]$Paths)
  $Paths | ForEach-Object {
    [PSCustomObject]@{
      Path = $_
      Exists = Test-Path -LiteralPath $_
      Type = Test-PathType -Path $_
    }
  } | Format-Table -AutoSize
}

function Invoke-Codex {
  param([string[]]$Arguments)
  Write-Host "`n> codex $($Arguments -join ' ')"
  & codex @Arguments
}

$CodexHome = Join-Path $env:USERPROFILE '.codex'
$OpenAILocal = Join-Path $env:LOCALAPPDATA 'OpenAI'
$BundledTmpRoot = Join-Path $CodexHome '.tmp\bundled-marketplaces\openai-bundled'
$BundledMarketplaceJson = Join-Path $BundledTmpRoot '.agents\plugins\marketplace.json'
$PluginCacheRoot = Join-Path $CodexHome 'plugins\cache\openai-bundled'

Write-Host "Mode: $(if ($Apply) { 'APPLY' } else { 'DIAGNOSE ONLY' })"
Write-Host "CodexHome: $CodexHome"

Write-Host "`n== Codex CLI =="
Get-Command codex | Format-List Source,Version,CommandType,Name

Write-Host "`n== Codex Desktop package =="
$Package = Get-AppxPackage OpenAI.Codex -ErrorAction SilentlyContinue | Select-Object -First 1
if ($Package) {
  $Package | Select-Object Name,PackageFullName,InstallLocation | Format-List
  $InstallBundledRoot = Join-Path $Package.InstallLocation 'app\resources\plugins\openai-bundled'
} else {
  Write-Warning 'OpenAI.Codex Appx package was not found.'
  $InstallBundledRoot = $null
}

Write-Host "`n== Current marketplace list =="
Invoke-Codex @('plugin', 'marketplace', 'list')

Write-Host "`n== Current plugin list entries =="
$pluginList = & codex plugin list
$pluginList | Select-String -Pattern 'openai-bundled|chrome|computer-use|Marketplace' -Context 0,0

Write-Host "`n== Important paths =="
$paths = @(
  $BundledTmpRoot,
  $BundledMarketplaceJson,
  $PluginCacheRoot,
  (Join-Path $PluginCacheRoot 'chrome'),
  (Join-Path $PluginCacheRoot 'computer-use'),
  (Join-Path $CodexHome 'config.toml'),
  (Join-Path $CodexHome 'plugins'),
  (Join-Path $OpenAILocal 'extension\com.openai.codexextension.json')
)
if ($InstallBundledRoot) { $paths += $InstallBundledRoot }
Show-PathStatus -Paths $paths

if (-not $Apply) {
  Write-Host "`nNo changes were made. Re-run with -Apply to back up and repair."
  exit 0
}

Write-Host "`n== Backup =="
$Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$BackupDir = Join-Path $BackupRoot "openai-bundled-repair-$Stamp"
New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null

$backupItems = @(
  @{ Source = (Join-Path $CodexHome 'plugins'); Name = 'plugins' },
  @{ Source = (Join-Path $CodexHome 'config.toml'); Name = 'config.toml' },
  @{ Source = (Join-Path $CodexHome '.codex-global-state.json'); Name = '.codex-global-state.json' },
  @{ Source = (Join-Path $CodexHome 'codex-global-state.json'); Name = 'codex-global-state.json' },
  @{ Source = (Join-Path $CodexHome 'chrome-native-hosts.json'); Name = 'chrome-native-hosts.json' },
  @{ Source = (Join-Path $OpenAILocal 'Codex\chrome-native-hosts.json'); Name = 'local-openai-codex-chrome-native-hosts.json' },
  @{ Source = (Join-Path $OpenAILocal 'extension\com.openai.codexextension.json'); Name = 'com.openai.codexextension.json' },
  @{ Source = $BundledTmpRoot; Name = 'tmp-bundled-marketplace-openai-bundled' }
)

$manifest = foreach ($item in $backupItems) {
  $src = $item.Source
  $dest = Join-Path $BackupDir $item.Name
  if (Test-Path -LiteralPath $src) {
    Copy-Item -LiteralPath $src -Destination $dest -Recurse -Force
    [PSCustomObject]@{ Source = $src; Backup = $dest; Status = 'copied' }
  } else {
    [PSCustomObject]@{ Source = $src; Backup = $dest; Status = 'missing' }
  }
}
$manifest | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $BackupDir 'backup-manifest.json') -Encoding UTF8
$manifest | Format-Table -AutoSize
Write-Host "BACKUP_DIR=$BackupDir"

if ((-not (Test-Path -LiteralPath $BundledMarketplaceJson)) -and $InstallBundledRoot -and (Test-Path -LiteralPath $InstallBundledRoot)) {
  Write-Host "`n== Recreate user bundled marketplace from Codex Desktop resources =="
  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $BundledTmpRoot) | Out-Null
  Copy-Item -LiteralPath $InstallBundledRoot -Destination $BundledTmpRoot -Recurse -Force
}

if (-not (Test-Path -LiteralPath $BundledMarketplaceJson)) {
  throw "Bundled marketplace JSON is still missing: $BundledMarketplaceJson"
}

Write-Host "`n== Register marketplace if needed =="
$marketplaces = & codex plugin marketplace list
if ($marketplaces -notmatch 'openai-bundled') {
  Invoke-Codex @('plugin', 'marketplace', 'add', $BundledTmpRoot)
} else {
  Write-Host 'openai-bundled marketplace is already registered.'
}

Write-Host "`n== Add or enable bundled plugins =="
Invoke-Codex @('plugin', 'add', 'chrome@openai-bundled')
Invoke-Codex @('plugin', 'add', 'computer-use@openai-bundled')

Write-Host "`n== Verification =="
Invoke-Codex @('plugin', 'marketplace', 'list')
Invoke-Codex @('plugin', 'list', '--marketplace', 'openai-bundled')

Write-Host "`n== Restore command template =="
Write-Host @"
Close Codex Desktop first, then run:

`$BackupDir = '$BackupDir'
`$CodexHome = Join-Path `$env:USERPROFILE '.codex'
`$OpenAILocal = Join-Path `$env:LOCALAPPDATA 'OpenAI'
Copy-Item -LiteralPath (Join-Path `$BackupDir 'config.toml') -Destination (Join-Path `$CodexHome 'config.toml') -Force
Copy-Item -LiteralPath (Join-Path `$BackupDir '.codex-global-state.json') -Destination (Join-Path `$CodexHome '.codex-global-state.json') -Force -ErrorAction SilentlyContinue
Copy-Item -LiteralPath (Join-Path `$BackupDir 'plugins') -Destination `$CodexHome -Recurse -Force
Copy-Item -LiteralPath (Join-Path `$BackupDir 'tmp-bundled-marketplace-openai-bundled') -Destination (Join-Path `$CodexHome '.tmp\bundled-marketplaces\openai-bundled') -Recurse -Force
Copy-Item -LiteralPath (Join-Path `$BackupDir 'com.openai.codexextension.json') -Destination (Join-Path `$OpenAILocal 'extension\com.openai.codexextension.json') -Force -ErrorAction SilentlyContinue
"@

Write-Host "`nRepair complete. Restart Codex Desktop and open a new thread to refresh plugin tools."
