# Failure Cases

Use this reference when deciding which layer to repair.

Only repair local configuration and plugin state for a lawfully installed Codex Desktop copy. Do not use these checks to bypass access controls, service restrictions, account permissions, licensing terms, or security protections, and do not redistribute files copied from an installed application.

## PATH Failures

Codex Desktop can inherit a PATH that lacks standard Windows directories. This appears in logs as:

- `spawn powershell.exe ENOENT`
- `spawn reg ENOENT`
- `spawn reg.exe ENOENT`
- `spawn tar ENOENT`

Repair by adding these directories to the user PATH:

- `%WINDIR%\System32`
- `%WINDIR%`
- `%WINDIR%\System32\Wbem`
- `%WINDIR%\System32\WindowsPowerShell\v1.0`

After changing PATH, fully quit and reopen Codex Desktop. Existing Desktop processes keep the old environment.

## Marketplace Mirror Failures

Current Codex expects:

```text
%USERPROFILE%\.codex\.tmp\bundled-marketplaces\openai-bundled\.agents\plugins\marketplace.json
```

If `.tmp\bundled-marketplaces\openai-bundled` contains only partial plugin folders, `codex plugin list` may omit `openai-bundled` or show bundled plugins as not installed. For local repair only, copy the bundled marketplace from the user's own installed Codex Desktop resources:

```text
<OpenAI.Codex InstallLocation>\app\resources\plugins\openai-bundled
```

## Locked Chrome Native Host

If logs show:

```text
EBUSY: resource busy or locked, rmdir ...\plugins\chrome\extension-host\windows\x64
```

stop `extension-host.exe`, then repair the marketplace mirror. The process is a Chrome native messaging host and can be restarted by Chrome.

## Chrome Extension Installed But Not Connected

If Chrome says the extension is installed/enabled but Codex UI says "browser extension not connected", verify:

- `HKCU\Software\Google\Chrome\NativeMessagingHosts\com.openai.codexextension`
- `%LOCALAPPDATA%\OpenAI\extension\com.openai.codexextension.json`
- `%USERPROFILE%\.codex\plugins\cache\openai-bundled\chrome\latest\extension-host\windows\x64\extension-host-config.json`
- `%USERPROFILE%\.codex\chrome-native-hosts.json`
- `%USERPROFILE%\.codex\chrome-native-hosts-v2.json`

Run the Chrome plugin's scripts:

```powershell
$node = "$env:LOCALAPPDATA\OpenAI\Codex\bin\<hash>\node.exe"
$chrome = "$env:USERPROFILE\.codex\plugins\cache\openai-bundled\chrome\latest"
& $node "$chrome\scripts\check-native-host-manifest.js" --json
& $node "$chrome\scripts\check-extension-installed.js" --json
```

Expected native host result: `correct: true`.

Expected extension result: `installed: true` and `enabled: true`.
