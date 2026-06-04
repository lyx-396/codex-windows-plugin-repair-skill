---
name: codex-windows-plugin-repair
description: Diagnose and repair Codex Desktop plugin problems on Windows, especially Browser, Chrome, and Computer Use failures caused by broken local marketplace mirrors already present in the installed app, missing .agents/plugins/marketplace.json files, locked extension-host.exe processes, stale chrome-native-hosts state, missing Chrome native host manifests, missing extension-host-config.json, or PATH failures such as spawn powershell.exe ENOENT, spawn reg ENOENT, and spawn tar ENOENT. Use only for local configuration and plugin-state repair on a lawfully installed Codex Desktop copy.
---

# Codex Windows Plugin Repair

## Safety Boundary

Start with local plugin state and Windows PATH repair. Do not uninstall, reinstall, modify, repackage, redistribute, or patch Codex Desktop. If local plugin-state repair is proven insufficient, stop and recommend official support, an official update, or a user-managed reinstall path.

Do not bypass access controls, service restrictions, account permissions, feature availability, licensing terms, or security protections. Do not reverse engineer, decompile, or extract proprietary code. Do not upload or publish logs, manifests, binaries, plugin bundles, or user files from a machine without explicit user review.

Do not run `Remove-AppxPackage`, `Add-AppxPackage`, `winget`, `npx`, or destructive cleanup while using this skill. Ask before stopping long-running user-visible apps. Stopping `extension-host.exe` is usually acceptable when it is locking the Codex Chrome plugin cache; explain that it is a child native-host process and Chrome can restart it.

Back up `config.toml`, `chrome-native-hosts.json`, native host manifests, and User PATH before changing them.

## Workflow

1. Inspect `codex plugin list` using the working bundled CLI under `%LOCALAPPDATA%\OpenAI\Codex\bin\*\codex.exe`; the WindowsApps `resources\codex.exe` may fail with access denied or old subcommands.
2. Read recent Desktop logs under `%LOCALAPPDATA%\Packages\OpenAI.Codex_2p2nqsd0c76g0\LocalCache\Local\Codex\Logs`.
3. Classify the failure:
   - `spawn powershell.exe ENOENT`: Windows PowerShell is not on the inherited PATH; bundled reconcile cannot stop Chrome native host processes.
   - `spawn reg ENOENT`: `reg.exe` is not on PATH; Chrome native messaging host registration fails and plugin install shows failure.
   - `spawn tar ENOENT`: `tar.exe` is not on PATH; primary runtime or plugin bundle extraction may fail.
   - `EBUSY ... plugins\chrome\extension-host\windows\x64`: `extension-host.exe` is still running and locking the marketplace/cache tree.
   - `not_in_bundled_marketplace_plugin_names`: `.codex\.tmp\bundled-marketplaces\openai-bundled` was regenerated without browser/chrome entries or without `.agents\plugins\marketplace.json`.
   - Chrome shows "extension not connected" while extension and registry look valid: check for missing `extension-host-config.json`, empty `.codex\chrome-native-hosts.json`, or stale v1/v2 native-host state.
4. Repair only the layer that is broken, then verify before moving deeper.

## Scripted Repair

Use the bundled script for repeatable diagnosis and repair:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\repair-codex-windows-plugins.ps1 -DiagnoseOnly
```

Common repair sequence:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\repair-codex-windows-plugins.ps1 -All
```

Targeted repairs:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\repair-codex-windows-plugins.ps1 -RepairPath
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\repair-codex-windows-plugins.ps1 -StopExtensionHost -RepairBundledMarketplace
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\repair-codex-windows-plugins.ps1 -RepairInstallState
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\repair-codex-windows-plugins.ps1 -RepairChromeNativeHost
```

The script avoids uninstall, reinstall, package modification, redistribution, and bypass work. It can add standard Windows directories to the user PATH, copy the bundled marketplace mirror from the user's installed Codex resources into that user's local Codex state, re-add bundled plugins with the Codex CLI, run the Chrome plugin's `installManifest.mjs`, generate `extension-host-config.json`, and repair `.codex\chrome-native-hosts.json`.

## Manual Checks

Check local command availability using a synthetic login PATH:

```powershell
$env:Path = (([Environment]::GetEnvironmentVariable('Path','Machine'), [Environment]::GetEnvironmentVariable('Path','User')) -join ';')
Get-Command powershell.exe,reg.exe,tar.exe
```

Verify Chrome plugin files:

```powershell
Test-Path "$env:USERPROFILE\.codex\.tmp\bundled-marketplaces\openai-bundled\.agents\plugins\marketplace.json"
Test-Path "$env:USERPROFILE\.codex\plugins\cache\openai-bundled\chrome\latest\extension-host\windows\x64\extension-host-config.json"
Test-Path "$env:LOCALAPPDATA\OpenAI\extension\com.openai.codexextension.json"
```

Verify Chrome extension and native host using the plugin scripts:

```powershell
$node = "$env:LOCALAPPDATA\OpenAI\Codex\bin\5b9024f90663758b\node.exe"
$chrome = "$env:USERPROFILE\.codex\plugins\cache\openai-bundled\chrome\latest"
& $node "$chrome\scripts\check-native-host-manifest.js" --json
& $node "$chrome\scripts\check-extension-installed.js" --json
```

Expected results include `correct: true` for the native host manifest and `installed: true`, `enabled: true` for the Chrome extension.

## Completion Criteria

`codex plugin list` shows:

```text
browser@openai-bundled       installed, enabled
chrome@openai-bundled        installed, enabled
computer-use@openai-bundled  installed, enabled
```

Recent Desktop logs no longer show `spawn powershell.exe ENOENT`, `spawn reg ENOENT`, `spawn tar ENOENT`, or `bundled_plugins_marketplace_resolve_failed EBUSY` after a full Codex Desktop restart.

If all local plugin, PATH, native host, and extension checks pass but the UI still blocks access, stop. Do not attempt feature-gate bypasses or package patching from this skill; recommend official support, an official update, or a user-managed reinstall path.
