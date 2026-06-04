# Codex Windows Plugin Repair Skill

Unofficial skill for diagnosing and repairing local Codex Desktop plugin state on Windows.

This repository is not affiliated with, endorsed by, or sponsored by OpenAI, Microsoft, Google, or GitHub. It does not redistribute Codex Desktop binaries, proprietary plugin bundles, Chrome extensions, or marketplace data. Use it only with a lawfully installed local copy of Codex Desktop and only to repair local configuration/state that your installation already contains.

It focuses on local plugin state: bundled marketplace mirrors already present in the installed app, Browser/Chrome/Computer Use install state, Chrome native messaging host files, missing `extension-host-config.json`, locked `extension-host.exe`, and broken Windows PATH entries that cause `spawn powershell.exe ENOENT`, `spawn reg ENOENT`, or `spawn tar ENOENT`.

The MIT license in this repository applies only to the original documentation and scripts in this repository. It does not grant rights to OpenAI, Codex, Microsoft, Chrome, GitHub, or any third-party software, services, trademarks, binaries, extensions, or plugin bundles.

This project is intentionally limited to local diagnosis and repair. It is not intended to bypass access controls, service restrictions, feature availability, account permissions, licensing terms, or security protections, and it does not instruct users to reverse engineer, decompile, modify, repackage, or redistribute Codex Desktop.

The skill lives in:

```text
codex-windows-plugin-repair/
```

Run the diagnostic script from that folder:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\repair-codex-windows-plugins.ps1 -DiagnoseOnly
```

Run the local repair workflow:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\repair-codex-windows-plugins.ps1 -All
```
