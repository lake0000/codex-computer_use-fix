---
name: codex-computer-use-fix
description: Diagnose and repair Windows Codex Desktop openai-bundled plugin registration problems, especially missing or unavailable chrome@openai-bundled and computer-use@openai-bundled, Computer Use unavailable states, bundled marketplace cache issues, and safe backup/restore before local plugin repair.
---

# Codex Computer Use Fix

Use this skill when a Windows Codex Desktop user reports that the Chrome or Computer Use plugin disappeared, shows unavailable, fails to load, or `codex plugin list` does not show `chrome@openai-bundled` / `computer-use@openai-bundled`.

## Safety Rules

- Diagnose first. Do not edit config, delete caches, or install plugins before reading the current state.
- Back up before every repair attempt.
- Do not modify `C:\Program Files\WindowsApps` ACLs and do not take ownership of WindowsApps.
- Do not delete the entire `.codex` directory.
- Do not print tokens, cookies, auth headers, or raw auth files.
- Prefer copying bundled plugin sources from Codex Desktop resources into a user-writable `.codex` location over changing protected directory permissions.

## Quick Workflow

1. Confirm the Windows environment and Codex CLI:

   ```powershell
   Get-Command codex | Format-List Source,Version,CommandType,Name
   Get-AppxPackage OpenAI.Codex | Select-Object Name,PackageFullName,InstallLocation
   ```

2. Run the bundled diagnostic script without changes:

   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts/repair-openai-bundled.ps1
   ```

3. Inspect these signals:

   - `codex plugin marketplace list` should include `openai-bundled`.
   - `codex plugin list --marketplace openai-bundled` should list `chrome` and `computer-use`.
   - `chrome@openai-bundled` and `computer-use@openai-bundled` should be `installed, enabled`.
   - `%USERPROFILE%\.codex\.tmp\bundled-marketplaces\openai-bundled\.agents\plugins\marketplace.json` should exist.
   - Codex Desktop install resources should contain `app\resources\plugins\openai-bundled`.

4. If repair is needed, run:

   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts/repair-openai-bundled.ps1 -Apply
   ```

5. After repair, restart Codex Desktop. Existing conversations may not refresh tool/plugin availability until a new Codex process or new thread starts.

## Manual Repair Pattern

Use this pattern when the script cannot be used or the user asks for explicit commands.

1. Create a timestamped backup under `%USERPROFILE%\codex-plugin-backups`.
2. Back up at minimum:

   ```text
   %USERPROFILE%\.codex\plugins
   %USERPROFILE%\.codex\config.toml
   %USERPROFILE%\.codex\.codex-global-state.json
   %USERPROFILE%\.codex\codex-global-state.json
   %USERPROFILE%\.codex\chrome-native-hosts.json
   %LOCALAPPDATA%\OpenAI\Codex\chrome-native-hosts.json
   %LOCALAPPDATA%\OpenAI\extension\com.openai.codexextension.json
   %USERPROFILE%\.codex\.tmp\bundled-marketplaces\openai-bundled
   ```

3. If the user-writable bundled marketplace is missing or incomplete, copy from:

   ```text
   <OpenAI.Codex InstallLocation>\app\resources\plugins\openai-bundled
   ```

   to:

   ```text
   %USERPROFILE%\.codex\.tmp\bundled-marketplaces\openai-bundled
   ```

4. Register the marketplace if absent:

   ```powershell
   codex plugin marketplace add "$env:USERPROFILE\.codex\.tmp\bundled-marketplaces\openai-bundled"
   ```

5. Install or enable both plugins:

   ```powershell
   codex plugin add chrome@openai-bundled
   codex plugin add computer-use@openai-bundled
   ```

6. Verify:

   ```powershell
   codex plugin marketplace list
   codex plugin list --marketplace openai-bundled
   codex plugin list
   ```

## Restore Guidance

When a repair created a backup, give the user a concrete restore block using that exact backup path. Close Codex Desktop first, then restore copied files. A typical restore shape is:

```powershell
$BackupDir = '<backup-dir>'
$CodexHome = Join-Path $env:USERPROFILE '.codex'
$OpenAILocal = Join-Path $env:LOCALAPPDATA 'OpenAI'

Copy-Item -LiteralPath (Join-Path $BackupDir 'config.toml') -Destination (Join-Path $CodexHome 'config.toml') -Force
Copy-Item -LiteralPath (Join-Path $BackupDir '.codex-global-state.json') -Destination (Join-Path $CodexHome '.codex-global-state.json') -Force -ErrorAction SilentlyContinue
Copy-Item -LiteralPath (Join-Path $BackupDir 'plugins') -Destination $CodexHome -Recurse -Force
Copy-Item -LiteralPath (Join-Path $BackupDir 'tmp-bundled-marketplace-openai-bundled') -Destination (Join-Path $CodexHome '.tmp\bundled-marketplaces\openai-bundled') -Recurse -Force
Copy-Item -LiteralPath (Join-Path $BackupDir 'com.openai.codexextension.json') -Destination (Join-Path $OpenAILocal 'extension\com.openai.codexextension.json') -Force -ErrorAction SilentlyContinue
```

## Common Diagnosis

- Marketplace JSON exists but `codex plugin marketplace list` does not include `openai-bundled`: register the local marketplace, then add `chrome@openai-bundled` and `computer-use@openai-bundled`.
- `marketplace file ... does not exist`: recreate `%USERPROFILE%\.codex\.tmp\bundled-marketplaces\openai-bundled` from the Codex Desktop install resource.
- Native host points into `.tmp` or `latest`: prefer a versioned plugin cache path. Do not hand-edit unless the plugin add flow fails and the exact expected executable path has been verified.
- WindowsApps copy or access errors: copy out from readable resources to user space; do not change WindowsApps permissions.
