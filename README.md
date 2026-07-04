# codex-computer_use-fix

Codex skill and helper script for diagnosing and repairing Windows Codex Desktop bundled plugin registration problems.

It is intended for cases where:

- `chrome@openai-bundled` or `computer-use@openai-bundled` is missing.
- Computer Use appears unavailable in Codex Desktop.
- `openai-bundled` files exist locally, but `codex plugin marketplace list` does not show the `openai-bundled` marketplace.
- The bundled marketplace cache or plugin cache needs a safe backup-first repair.

## Contents

- `SKILL.md` - Codex skill instructions.
- `agents/openai.yaml` - Codex UI metadata.
- `scripts/repair-openai-bundled.ps1` - PowerShell diagnostic and optional repair script.

## Usage

Run diagnostics only:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/repair-openai-bundled.ps1
```

Back up and repair:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/repair-openai-bundled.ps1 -Apply
```

The repair mode backs up user Codex plugin/config state under:

```text
%USERPROFILE%\codex-plugin-backups
```

The script prints a restore command template with the exact backup path it created.

## Safety

This workflow does not modify `C:\Program Files\WindowsApps` permissions and does not take ownership of protected Windows app directories. It repairs by registering the local `openai-bundled` marketplace and enabling the bundled Chrome and Computer Use plugins from user-writable Codex paths.
