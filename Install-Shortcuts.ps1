# Creates Startup + Start Menu shortcuts for Game Mode Tray (run from repo root)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$vbs = Join-Path $here 'Launch-GameMode.vbs'
if (-not (Test-Path $vbs)) { throw "Missing $vbs" }

$sh = New-Object -ComObject WScript.Shell
$targets = @(
  (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup\Game Mode.lnk'),
  (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Game Mode.lnk')
)
foreach ($path in $targets) {
  $s = $sh.CreateShortcut($path)
  $s.TargetPath = $vbs
  $s.WorkingDirectory = $here
  $s.Description = 'Game Mode Tray — toggle Max Performance for gaming'
  $s.Save()
  Write-Host "Created $path"
}
Write-Host 'Done. Pin "Game Mode" from the Start menu to the taskbar if you want.'
