# Game Mode Tray (Acer Nitro ANV15-51)

Lightweight Windows tray app that toggles a **Game On / Game Off** profile for gaming laptops (built for Acer Nitro ANV15-51 with RTX 4050, works on any Windows 11 PC with matching power-plan GUIDs or easy edits).

- Starts with Windows (optional Startup shortcut)
- Pin to taskbar
- Always boots in **Off** (safe daily default)
- No shady registry “FPS” packs, no Defender/mitigation disable

## What Game On does

1. Switches power plan to **Desempenho Máximo** (Ultimate Performance-style plan GUID used on this Nitro)
2. Enables Windows Game Mode
3. Soft-stops **OneDrive** and **Phone Link** (`PhoneExperienceHost`) only
4. Does **not** touch Windows Defender, NitroSense, or BCD

**Game Off** restores the **Acer** power plan and restarts OneDrive.

> If your PC uses different power-plan GUIDs, edit `$script:PlanMax` and `$script:PlanAcer` at the top of `GameModeTray.ps1` (`powercfg /list` to find yours).

## Install

```powershell
git clone https://github.com/Diegovisk/game-mode-tray.git
cd game-mode-tray
```

1. Double-click `Launch-GameMode.vbs` (or run `Launch-GameMode.cmd`).
2. Find the gray tray icon (check the overflow `^` near the clock).
3. Left-click to toggle On/Off (green = On).

### Start with Windows

Copy or create a shortcut to `Launch-GameMode.vbs` in:

`%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\`

### Pin to taskbar

Create a Start Menu shortcut to `Launch-GameMode.vbs`, then: Start → **Game Mode** → right-click → **Pin to taskbar**.

Or run this once from the repo folder (PowerShell):

```powershell
$sh = New-Object -ComObject WScript.Shell
$here = (Get-Location).Path
$startup = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup\Game Mode.lnk'
$programs = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Game Mode.lnk'
foreach ($path in @($startup, $programs)) {
  $s = $sh.CreateShortcut($path)
  $s.TargetPath = Join-Path $here 'Launch-GameMode.vbs'
  $s.WorkingDirectory = $here
  $s.Description = 'Game Mode Tray'
  $s.Save()
}
Write-Host 'Shortcuts created. Pin "Game Mode" from the Start menu if you want it on the taskbar.'
```

## Manual checklist (still matters)

- **Plug in** for serious sessions
- **NitroSense** → Performance while gaming
- Free **C:** space (aim ≥50–80 GB) if the OS drive is nearly full
- Set the laptop panel to **max refresh** when plugged in (not 60 Hz)
- NVIDIA App: High-performance GPU + Max Performance per game
- Cap FPS near refresh; use DLSS on 6 GB laptop GPUs

## Files

| File | Role |
|------|------|
| `GameModeTray.ps1` | Tray app |
| `Launch-GameMode.vbs` | Silent launcher |
| `Launch-GameMode.cmd` | Alternate launcher |
| `Install-Shortcuts.ps1` | Creates Startup + Start Menu shortcuts |

State: `%LOCALAPPDATA%\GameModeTray\state.json`

## Uninstall

1. Exit from the tray menu
2. Delete the Startup / Start Menu **Game Mode** shortcuts
3. Delete the clone folder

## License

MIT
