param(
  [switch]$DiagnoseOnly,
  [switch]$All,
  [switch]$RepairPath,
  [switch]$StopExtensionHost,
  [switch]$RepairBundledMarketplace,
  [switch]$RepairInstallState,
  [switch]$RepairChromeNativeHost
)

$ErrorActionPreference = 'Stop'

function Write-Step([string]$Message) {
  Write-Host "==> $Message"
}

function Resolve-CodexHome {
  if ($env:CODEX_HOME -and $env:CODEX_HOME.Trim()) {
    return $env:CODEX_HOME
  }
  return (Join-Path $env:USERPROFILE '.codex')
}

function Ensure-Directory([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
    New-Item -ItemType Directory -Force -Path $Path | Out-Null
  }
}

function Backup-FileIfPresent([string]$Path, [string]$BackupRoot, [string]$Label) {
  if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
    return $null
  }
  Ensure-Directory $BackupRoot
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
  $backup = Join-Path $BackupRoot "$Label.$stamp.bak"
  Copy-Item -LiteralPath $Path -Destination $backup -Force
  return $backup
}

function Get-OpenAICodexPackage {
  $pkg = Get-AppxPackage -Name OpenAI.Codex -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $pkg) {
    throw 'OpenAI.Codex AppX package was not found.'
  }
  return $pkg
}

function Get-OpenAIBundledMarketplaceSource {
  $pkg = Get-OpenAICodexPackage
  $source = Join-Path $pkg.InstallLocation 'app\resources\plugins\openai-bundled'
  if (-not (Test-Path -LiteralPath (Join-Path $source '.agents\plugins\marketplace.json') -PathType Leaf)) {
    throw "OpenAI bundled marketplace source is incomplete: $source"
  }
  return $source
}

function Get-CodexCli {
  $config = Join-Path (Resolve-CodexHome) 'config.toml'
  if (Test-Path -LiteralPath $config -PathType Leaf) {
    $match = Select-String -LiteralPath $config -Pattern "CODEX_CLI_PATH\s*=\s*'([^']+)'" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($match -and (Test-Path -LiteralPath $match.Matches[0].Groups[1].Value -PathType Leaf)) {
      return $match.Matches[0].Groups[1].Value
    }
  }

  $bin = Join-Path $env:LOCALAPPDATA 'OpenAI\Codex\bin'
  if (Test-Path -LiteralPath $bin -PathType Container) {
    $candidates = Get-ChildItem -LiteralPath $bin -Recurse -Filter codex.exe -File -ErrorAction SilentlyContinue |
      Sort-Object LastWriteTime -Descending
    foreach ($candidate in $candidates) {
      $help = & $candidate.FullName plugin --help 2>$null
      if ($LASTEXITCODE -eq 0 -and ($help -join "`n") -match '\blist\b') {
        return $candidate.FullName
      }
    }
  }

  throw 'Could not find a working Codex CLI with plugin list/add support.'
}

function Get-CodexNode {
  $bin = Join-Path $env:LOCALAPPDATA 'OpenAI\Codex\bin'
  $nodes = Get-ChildItem -LiteralPath $bin -Recurse -Filter node.exe -File -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending
  if ($nodes) {
    return $nodes[0].FullName
  }
  $cmd = Get-Command node.exe -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($cmd) {
    return $cmd.Source
  }
  throw 'Could not find node.exe.'
}

function Get-NodeReplPath {
  $bin = Join-Path $env:LOCALAPPDATA 'OpenAI\Codex\bin'
  $items = Get-ChildItem -LiteralPath $bin -Recurse -Filter node_repl.exe -File -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending
  if ($items) {
    return $items[0].FullName
  }
  return $null
}

function Set-SyntheticPath {
  $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
  $user = [Environment]::GetEnvironmentVariable('Path', 'User')
  $env:Path = (($machine, $user) -join ';')
}

function Repair-UserPath {
  $standardDirs = @(
    (Join-Path $env:WINDIR 'System32'),
    $env:WINDIR,
    (Join-Path $env:WINDIR 'System32\Wbem'),
    (Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0')
  )

  foreach ($dir in $standardDirs) {
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
      throw "Standard Windows path is missing: $dir"
    }
  }

  $codexHome = Resolve-CodexHome
  $backupRoot = Join-Path $codexHome 'backups\env'
  Ensure-Directory $backupRoot
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
  $backup = Join-Path $backupRoot "UserPath.$stamp.standard-windows-paths.bak.txt"
  $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
  Set-Content -LiteralPath $backup -Value ($userPath -as [string]) -Encoding UTF8

  $parts = @()
  if ($userPath) {
    $parts = $userPath -split ';' | Where-Object { $_ -and $_.Trim() -ne '' }
  }

  foreach ($dir in $standardDirs) {
    $already = $parts | Where-Object { $_.TrimEnd('\') -ieq $dir.TrimEnd('\') }
    if (-not $already) {
      $parts += $dir
    }
  }

  [Environment]::SetEnvironmentVariable('Path', ($parts -join ';'), 'User')
  Set-SyntheticPath
  Write-Step "User PATH repaired; backup: $backup"
}

function Stop-ChromeExtensionHost {
  $procs = Get-Process -Name extension-host -ErrorAction SilentlyContinue
  if (-not $procs) {
    Write-Step 'No extension-host.exe process is running.'
    return
  }
  $procs | Select-Object Id, Path | Format-Table -AutoSize
  $procs | Stop-Process -Force
  Write-Step "Stopped extension-host process count: $($procs.Count)"
}

function Repair-BundledMarketplace {
  $codexHome = Resolve-CodexHome
  $source = Get-OpenAIBundledMarketplaceSource
  $target = Join-Path $codexHome '.tmp\bundled-marketplaces\openai-bundled'
  Ensure-Directory $target
  Ensure-Directory (Join-Path $target 'plugins')

  Copy-Item -LiteralPath (Join-Path $source '.agents') -Destination $target -Recurse -Force
  foreach ($name in @('browser', 'chrome', 'computer-use', 'latex', 'sites')) {
    Copy-Item -LiteralPath (Join-Path $source "plugins\$name") -Destination (Join-Path $target 'plugins') -Recurse -Force
    Write-Step "Mirrored bundled plugin: $name"
  }
}

function Repair-PluginInstallState {
  $codexHome = Resolve-CodexHome
  $config = Join-Path $codexHome 'config.toml'
  Backup-FileIfPresent $config (Join-Path $codexHome 'backups\config') 'config.toml.plugin-repair' | Out-Null
  $cli = Get-CodexCli
  foreach ($plugin in @('browser@openai-bundled', 'chrome@openai-bundled', 'computer-use@openai-bundled')) {
    & $cli plugin add $plugin
    if ($LASTEXITCODE -ne 0) {
      Write-Step "Warning: plugin add failed for $plugin with exit code $LASTEXITCODE"
    }
  }
}

function Repair-ChromeNativeHost {
  Set-SyntheticPath
  $codexHome = Resolve-CodexHome
  $chromeRoot = Join-Path $codexHome 'plugins\cache\openai-bundled\chrome\latest'
  $installManifest = Join-Path $chromeRoot 'scripts\installManifest.mjs'
  $pluginJson = Join-Path $chromeRoot '.codex-plugin\plugin.json'
  if (-not (Test-Path -LiteralPath $installManifest -PathType Leaf)) {
    throw "Chrome installManifest.mjs is missing: $installManifest"
  }
  if (-not (Test-Path -LiteralPath $pluginJson -PathType Leaf)) {
    throw "Chrome plugin.json is missing: $pluginJson"
  }
  $pluginVersion = (Get-Content -Raw -LiteralPath $pluginJson | ConvertFrom-Json).version
  if (-not $pluginVersion) {
    throw "Could not read Chrome plugin version from $pluginJson"
  }

  $backupRoot = Join-Path $codexHome 'backups\chrome-native-host'
  Backup-FileIfPresent (Join-Path $env:LOCALAPPDATA 'OpenAI\extension\com.openai.codexextension.json') $backupRoot 'com.openai.codexextension.json' | Out-Null
  Backup-FileIfPresent (Join-Path $codexHome 'chrome-native-hosts.json') $backupRoot 'chrome-native-hosts.json' | Out-Null

  $node = Get-CodexNode
  $nodeRepl = Get-NodeReplPath
  $runtime = @{
    codexCliPath = Get-CodexCli
    nodePath = $node
    nodeReplPath = $nodeRepl
  } | ConvertTo-Json -Compress
  $env:CODEX_RUNTIME_JSON = $runtime

  $script = @'
import { pathToFileURL } from "node:url";
const installPath = process.argv[2];
const mod = await import(pathToFileURL(installPath).href);
await mod.install({ appServerRuntimePaths: JSON.parse(process.env.CODEX_RUNTIME_JSON) });
console.log("installManifest completed");
'@
  $script | & $node --input-type=module - $installManifest
  if ($LASTEXITCODE -ne 0) {
    throw "installManifest failed with exit code $LASTEXITCODE"
  }

  $configPath = Join-Path $chromeRoot 'extension-host\windows\x64\extension-host-config.json'
  if (-not (Test-Path -LiteralPath $configPath -PathType Leaf)) {
    throw "extension-host-config.json was not generated: $configPath"
  }

  $pkg = Get-OpenAICodexPackage
  $state = [ordered]@{
    schemaVersion = 1
    chromeNativeHosts = @([ordered]@{
      schemaVersion = 1
      browserClientPath = (Join-Path $chromeRoot 'scripts\browser-client.mjs')
      codexCliPath = Get-CodexCli
      codexHome = $codexHome
      extensionHostPath = (Join-Path $chromeRoot 'extension-host\windows\x64\extension-host.exe')
      extensionIds = @('hehggadaopoacecdllhhajmbjkdcmajg')
      nativeHostName = 'com.openai.codexextension'
      nodePath = $node
      nodeReplPath = $nodeRepl
      pluginVersion = $pluginVersion
      proxyHost = '127.0.0.1'
      proxyPort = 0
      resourcesPath = (Join-Path $pkg.InstallLocation 'app\resources')
      updatedAt = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
    })
  }
  $state | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $codexHome 'chrome-native-hosts.json') -Encoding UTF8
  Write-Step 'Chrome native host manifest/config/state repaired.'
}

function Show-Diagnostics {
  Set-SyntheticPath
  Write-Step 'Command resolution'
  foreach ($name in @('powershell.exe', 'reg.exe', 'tar.exe')) {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { Write-Host "  $name -> $($cmd.Source)" } else { Write-Host "  $name -> MISSING" }
  }

  $codexHome = Resolve-CodexHome
  $paths = @(
    (Join-Path $codexHome '.tmp\bundled-marketplaces\openai-bundled\.agents\plugins\marketplace.json'),
    (Join-Path $codexHome '.tmp\bundled-marketplaces\openai-bundled\plugins\chrome\.codex-plugin\plugin.json'),
    (Join-Path $codexHome 'plugins\cache\openai-bundled\chrome\latest\extension-host\windows\x64\extension-host-config.json'),
    (Join-Path $env:LOCALAPPDATA 'OpenAI\extension\com.openai.codexextension.json'),
    (Join-Path $codexHome 'chrome-native-hosts.json'),
    (Join-Path $codexHome 'chrome-native-hosts-v2.json')
  )

  Write-Step 'Key files'
  foreach ($path in $paths) {
    Write-Host "  $((Test-Path -LiteralPath $path))  $path"
  }

  Write-Step 'Plugin list'
  try {
    $cli = Get-CodexCli
    & $cli plugin list | Select-String -Pattern 'openai-bundled|browser@openai-bundled|chrome@openai-bundled|computer-use@openai-bundled'
  } catch {
    Write-Host "  plugin list failed: $($_.Exception.Message)"
  }
}

if ($All) {
  $RepairPath = $true
  $StopExtensionHost = $true
  $RepairBundledMarketplace = $true
  $RepairInstallState = $true
  $RepairChromeNativeHost = $true
}

Show-Diagnostics
if ($DiagnoseOnly) {
  return
}

if ($RepairPath) { Repair-UserPath }
if ($StopExtensionHost) { Stop-ChromeExtensionHost }
if ($RepairBundledMarketplace) { Repair-BundledMarketplace }
if ($RepairInstallState) { Repair-PluginInstallState }
if ($RepairChromeNativeHost) { Repair-ChromeNativeHost }

Show-Diagnostics
