# GameModeTray.ps1 — Acer Nitro Game Mode tray toggle
# Starts Off by default. Left-click tray icon or use menu to toggle.

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- Single instance ---
$mutex = New-Object System.Threading.Mutex($false, 'Global\GameModeTray_ANV15')
if (-not $mutex.WaitOne(0, $false)) {
  [System.Windows.Forms.MessageBox]::Show(
    'Game Mode Tray is already running (check the system tray).',
    'Game Mode',
    [System.Windows.Forms.MessageBoxButtons]::OK,
    [System.Windows.Forms.MessageBoxIcon]::Information
  ) | Out-Null
  exit 0
}

$script:PlanMax = '08fbe3fa-3e65-4981-9267-ba0ad9b5d2ca'   # Desempenho Maximo
$script:PlanAcer = '12631896-0550-462b-9b14-090b65275fa1'  # Acer
$script:StateDir = Join-Path $env:LOCALAPPDATA 'GameModeTray'
$script:StatePath = Join-Path $script:StateDir 'state.json'
$script:GameModeOn = $false
$script:Stopped = @()

New-Item -ItemType Directory -Force -Path $script:StateDir | Out-Null

function Get-ActivePlanGuid {
  $out = powercfg /getactivescheme 2>&1 | Out-String
  if ($out -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') {
    return $Matches[1].ToLowerInvariant()
  }
  return ''
}

function Get-ActivePlanName {
  $out = powercfg /getactivescheme 2>&1 | Out-String
  if ($out -match '\(([^)]+)\)') { return $Matches[1].Trim() }
  return 'Unknown'
}

function Set-PowerPlan([string]$guid) {
  & powercfg /setactive $guid | Out-Null
}

function Enable-WindowsGameMode {
  $paths = @(
    'HKCU:\Software\Microsoft\GameBar',
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'
  )
  foreach ($p in $paths) {
    if (-not (Test-Path $p)) { New-Item -Path $p -Force | Out-Null }
  }
  New-ItemProperty -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AutoGameModeEnabled' -PropertyType DWord -Value 1 -Force | Out-Null
  New-ItemProperty -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AllowAutoGameMode' -PropertyType DWord -Value 1 -Force | Out-Null
  # Do not force GameDVR on; leave capture preference alone except ensure Game Mode on
}

function Stop-TrimTargets {
  $script:Stopped = @()
  $targets = @(
    @{ Name = 'OneDrive'; Restart = { Start-Process "$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe" -ErrorAction SilentlyContinue } },
    @{ Name = 'PhoneExperienceHost'; Restart = $null }
  )
  foreach ($t in $targets) {
    $procs = Get-Process -Name $t.Name -ErrorAction SilentlyContinue
    if ($procs) {
      foreach ($p in $procs) {
        try {
          $p.CloseMainWindow() | Out-Null
          Start-Sleep -Milliseconds 400
          if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
        } catch { }
      }
      $script:Stopped += [pscustomobject]@{ Name = $t.Name }
    }
  }
}

function Start-TrimTargets {
  # OneDrive
  $od = Join-Path $env:LOCALAPPDATA 'Microsoft\OneDrive\OneDrive.exe'
  if (Test-Path $od) {
    $running = Get-Process -Name 'OneDrive' -ErrorAction SilentlyContinue
    if (-not $running) {
      Start-Process $od -ErrorAction SilentlyContinue
    }
  }
  # Phone Link / PhoneExperienceHost is started by the user or system as needed — do not force relaunch
  $script:Stopped = @()
}

function Save-State {
  $obj = [ordered]@{
    gameModeOn = [bool]$script:GameModeOn
    stopped    = @($script:Stopped | ForEach-Object { $_.Name })
    updated    = (Get-Date).ToString('o')
  }
  ($obj | ConvertTo-Json) | Set-Content -Path $script:StatePath -Encoding UTF8
}

function New-StatusIcon([bool]$on) {
  $bmp = New-Object System.Drawing.Bitmap 16, 16
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.Clear([System.Drawing.Color]::Transparent)
  $color = if ($on) { [System.Drawing.Color]::FromArgb(40, 180, 80) } else { [System.Drawing.Color]::FromArgb(120, 120, 120) }
  $brush = New-Object System.Drawing.SolidBrush $color
  $g.FillEllipse($brush, 1, 1, 13, 13)
  $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::White), 1.5
  if ($on) {
    # small bolt-ish line
    $g.DrawLine($pen, 8, 3, 6, 8)
    $g.DrawLine($pen, 6, 8, 10, 8)
    $g.DrawLine($pen, 10, 8, 8, 13)
  }
  $g.Dispose()
  $brush.Dispose()
  $pen.Dispose()
  $icon = [System.Drawing.Icon]::FromHandle($bmp.GetHicon())
  return $icon
}

function Update-Ui {
  $plan = Get-ActivePlanName
  $mode = if ($script:GameModeOn) { 'ON' } else { 'OFF' }
  $script:Notify.Text = "Game Mode: $mode | Plan: $plan"
  if ($script:IconOn) { $script:IconOn.Dispose() }
  if ($script:IconOff) { $script:IconOff.Dispose() }
  $script:IconOn = New-StatusIcon $true
  $script:IconOff = New-StatusIcon $false
  $script:Notify.Icon = if ($script:GameModeOn) { $script:IconOn } else { $script:IconOff }
  $script:MenuOn.Enabled = -not $script:GameModeOn
  $script:MenuOff.Enabled = $script:GameModeOn
  $script:Form.Text = "Game Mode ($mode)"
}

function Enable-GameMode {
  Set-PowerPlan $script:PlanMax
  Enable-WindowsGameMode
  Stop-TrimTargets
  $script:GameModeOn = $true
  Save-State
  Update-Ui
  $script:Notify.ShowBalloonTip(
    2500,
    'Game Mode ON',
    "Power: $(Get-ActivePlanName). Also set NitroSense to Performance and plug in.",
    [System.Windows.Forms.ToolTipIcon]::Info
  )
}

function Disable-GameMode {
  Set-PowerPlan $script:PlanAcer
  Start-TrimTargets
  $script:GameModeOn = $false
  Save-State
  Update-Ui
  $script:Notify.ShowBalloonTip(
    2000,
    'Game Mode OFF',
    "Restored: $(Get-ActivePlanName).",
    [System.Windows.Forms.ToolTipIcon]::Info
  )
}

function Toggle-GameMode {
  if ($script:GameModeOn) { Disable-GameMode } else { Enable-GameMode }
}

# --- UI ---
$script:Form = New-Object System.Windows.Forms.Form
$script:Form.Text = 'Game Mode (OFF)'
$script:Form.Size = New-Object System.Drawing.Size 280, 120
$script:Form.StartPosition = 'CenterScreen'
$script:Form.FormBorderStyle = 'FixedSingle'
$script:Form.MaximizeBox = $false
$script:Form.MinimizeBox = $true
$script:Form.ShowInTaskbar = $true
$script:Form.WindowState = 'Minimized'

$label = New-Object System.Windows.Forms.Label
$label.AutoSize = $false
$label.Dock = 'Fill'
$label.TextAlign = 'MiddleCenter'
$label.Font = New-Object System.Drawing.Font 'Segoe UI', 10
$label.Text = "Game Mode Tray`nClick the tray icon to toggle.`nMinimize keeps it on the taskbar."
$script:Form.Controls.Add($label)

$script:Menu = New-Object System.Windows.Forms.ContextMenuStrip
$script:MenuOn = New-Object System.Windows.Forms.ToolStripMenuItem 'Game On'
$script:MenuOff = New-Object System.Windows.Forms.ToolStripMenuItem 'Game Off'
$script:MenuToggle = New-Object System.Windows.Forms.ToolStripMenuItem 'Toggle'
$script:MenuExit = New-Object System.Windows.Forms.ToolStripMenuItem 'Exit'
[void]$script:Menu.Items.Add($script:MenuOn)
[void]$script:Menu.Items.Add($script:MenuOff)
[void]$script:Menu.Items.Add($script:MenuToggle)
[void]$script:Menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
[void]$script:Menu.Items.Add($script:MenuExit)

$script:Notify = New-Object System.Windows.Forms.NotifyIcon
$script:Notify.Visible = $true
$script:Notify.ContextMenuStrip = $script:Menu
$script:IconOn = $null
$script:IconOff = $null

$script:MenuOn.add_Click({ Enable-GameMode })
$script:MenuOff.add_Click({ Disable-GameMode })
$script:MenuToggle.add_Click({ Toggle-GameMode })
$script:MenuExit.add_Click({
  if ($script:GameModeOn) { Disable-GameMode }
  $script:Notify.Visible = $false
  $script:Form.Close()
  [System.Windows.Forms.Application]::Exit()
})

$script:Notify.add_MouseClick({
  param($sender, $e)
  if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
    Toggle-GameMode
  }
})

$script:Form.add_Resize({
  if ($script:Form.WindowState -eq 'Minimized') {
    # keep taskbar presence; also ensure tray visible
    $script:Notify.Visible = $true
  }
})

$script:Form.add_FormClosing({
  param($sender, $e)
  if ($e.CloseReason -eq [System.Windows.Forms.CloseReason]::UserClosing) {
    # X button -> hide to tray instead of exit (Exit menu fully quits)
    $e.Cancel = $true
    $script:Form.WindowState = 'Minimized'
    $script:Notify.Visible = $true
  }
})

# Always start Off (per plan), regardless of leftover state
$script:GameModeOn = $false
# Align power plan to Acer on startup if we left Max active from a crash mid-session
try {
  $active = Get-ActivePlanGuid
  if ($active -eq $script:PlanMax.ToLowerInvariant()) {
    Set-PowerPlan $script:PlanAcer
  }
} catch { }
Save-State
Update-Ui

[System.Windows.Forms.Application]::EnableVisualStyles()
[System.Windows.Forms.Application]::Run($script:Form)

$script:Notify.Visible = $false
$script:Notify.Dispose()
if ($script:IconOn) { $script:IconOn.Dispose() }
if ($script:IconOff) { $script:IconOff.Dispose() }
try { $mutex.ReleaseMutex() } catch { }
