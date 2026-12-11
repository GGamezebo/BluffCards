<#
.SYNOPSIS
  Starts N game clients side by side, each on its own guest account (`--profile=<name>`).

.EXAMPLE
  .\tools\run_clients.ps1                     # 2 clients: p1, p2
  .\tools\run_clients.ps1 -Count 4            # p1..p4
  .\tools\run_clients.ps1 -Count 3 -Server 127.0.0.1 -Port 7350
  .\tools\run_clients.ps1 -Close              # stop the clients started by this script
  .\tools\run_clients.ps1 -List               # running clients: "<profile> <pid>" per line

.NOTES
  Each profile keeps its own device id in user://device_id_<profile>.txt, so the same profile name
  logs in to the same account next time. Server: online_local.tres unless -Server/-Port/-Ssl are given.
  Godot: -Godot, else $env:GODOT, else the exe behind the `godot` WinGet shim, else `godot` on PATH.
#>
param(
	[int]$Count = 2,
	[string]$Prefix = "p",
	[string]$Server = "",
	[int]$Port = 0,
	[switch]$Ssl,
	[string]$Godot = "",
	[int]$Width = 390,
	[int]$Height = 844,
	[switch]$Close,
	[switch]$List
)

$project = Split-Path -Parent $PSScriptRoot

function Get-Clients {
	Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'" |
		Where-Object { $_.CommandLine -match "--profile=" -and $_.CommandLine -match [regex]::Escape($project) }
}

if ($Close) {
	Get-Clients | ForEach-Object { Write-Host "> Stop-Process -Id $($_.ProcessId)"; Stop-Process -Id $_.ProcessId -Confirm:$false; Write-Host "stopped $($_.ProcessId)" }
	return
}

# One line per running client: "<profile> <pid>".
if ($List) {
	Get-Clients | ForEach-Object {
		if ($_.CommandLine -match "--profile=(\S+)") { Write-Output "$($Matches[1]) $($_.ProcessId)" }
	}
	return
}

# The game exe itself: a .cmd shim would open an extra console window per client.
function Find-Godot {
	if ($Godot) { return $Godot }
	if ($env:GODOT) { return $env:GODOT }
	$cmd = Get-Command godot -ErrorAction SilentlyContinue
	if ($cmd -and $cmd.Source -like "*.cmd") {
		foreach ($line in Get-Content $cmd.Source) {
			if ($line -match '"([^"]+\.exe)"' -and (Test-Path $Matches[1])) { return $Matches[1] }
		}
	}
	if ($cmd) { return $cmd.Source }
	throw "Godot not found: pass -Godot <path to Godot exe> or set `$env:GODOT."
}
$exe = Find-Godot

# Server overrides are read from the environment by OnlineConfig.load_overrides (children inherit them).
if ($Server) { $env:BLUFF_NAKAMA_HOST = $Server }
if ($Port -gt 0) { $env:BLUFF_NAKAMA_PORT = "$Port" }
if ($Ssl) { $env:BLUFF_NAKAMA_SSL = "1" }

# Lay the windows out left to right, wrapping onto the next row with a small offset.
Add-Type -AssemblyName System.Windows.Forms
$screen = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$gap = 8
$perRow = [Math]::Max(1, [Math]::Floor(($screen.Width - $gap) / ($Width + $gap)))

for ($i = 0; $i -lt $Count; $i++) {
	$name = "$Prefix$($i + 1)"
	$x = $screen.X + $gap + ($i % $perRow) * ($Width + $gap)
	$y = $screen.Y + 32 + [Math]::Floor($i / $perRow) * 60
	$argList = @("--path", "`"$project`"", "--resolution", "${Width}x${Height}", "--position", "$x,$y", "--", "--profile=$name")
	Write-Host "> $exe $($argList -join ' ')"
	$proc = Start-Process -FilePath $exe -ArgumentList $argList -PassThru
	Write-Host "started $name (pid $($proc.Id)) at $x,$y"
}
