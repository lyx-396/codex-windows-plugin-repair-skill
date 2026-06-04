# Codex Windows Plugin Repair Skill

Skill for diagnosing and repairing Codex Desktop plugin problems on Windows without reinstalling or repacking Codex Desktop.

It focuses on local plugin state: bundled marketplace mirrors, Browser/Chrome/Computer Use install state, Chrome native messaging host files, missing `extension-host-config.json`, locked `extension-host.exe`, and broken Windows PATH entries that cause `spawn powershell.exe ENOENT`, `spawn reg ENOENT`, or `spawn tar ENOENT`.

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
