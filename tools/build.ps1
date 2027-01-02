<#
.SYNOPSIS
  Builds BluffCards for one or several platforms into build/packages/<target>, weighs the package and looks for
  stray files (package_check.py). Puts nothing on any host or store.

.EXAMPLE
  .\tools\build.ps1 -List                      # targets and what each of them still needs
  .\tools\build.ps1 -Target itch               # build/packages/itch + build/packages/itch.zip
  .\tools\build.ps1 -Target yandex,vk -AnyServer
  .\tools\build.ps1 -Target yandex -Source build\release-src   # the version of the last deploy_release.ps1

.NOTES
  The client takes the server address from online_local.tres of the source folder. A build for a store must look
  for the release server; -AnyServer builds it anyway, for a try.
  Release key of Android: environment variables GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER, _PASSWORD.
#>
param(
	[string[]]$Target = @(),
	[string]$Source = "",
	[string]$Godot = "",
	[switch]$AnyServer,
	[switch]$List
)

$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\build_targets.ps1"
. "$PSScriptRoot\host_sites.ps1"
$Target = @($Target | ForEach-Object { $_ -split "," } | Where-Object { $_ })
$src = if ($Source) { (Resolve-Path $Source).Path } else { $project }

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

# What is missing for the target, in words; nothing = it can be built here.
function Get-Missing($t) {
	foreach ($need in @($t.Needs)) {
		switch ($need) {
			"debug key" { if (-not (Test-Path "$env:APPDATA\Godot\keystores\debug.keystore")) { "debug key of Android (Godot creates it: Editor Settings, Export, Android)" } }
			"release key" { if (-not $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH) { "release key of Android: set GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER and _PASSWORD" } }
			"gradle template" { if (-not (Test-Path "$src\android\build\build.gradle")) { "Android build template (Godot: Project, Install Android Build Template)" } }
			"apple team" { if ((Get-Content "$src\export_presets.cfg" -Raw) -match 'app_store_team_id=""') { "Apple Team ID in the iOS preset; the project made here is then built in Xcode on a Mac" } }
		}
	}
}

function Get-ClientServer {
	$path = "$src\online_local.tres"
	if (-not (Test-Path $path)) { return "127.0.0.1" }
	if ((Get-Content $path -Raw) -match '(?m)^host\s*=\s*"([^"]*)"') { return $Matches[1] }
	return "127.0.0.1"
}

if ($List -or $Target.Count -eq 0) {
	foreach ($name in $BuildTargets.Keys) {
		$missing = @(Get-Missing $BuildTargets[$name])
		$state = if ($missing.Count) { "needs: " + ($missing -join "; ") } else { "ready" }
		Write-Output ("{0,-12} {1,-20} {2}" -f $name, $BuildTargets[$name].Preset, $state)
	}
	exit 0
}

$release = ([Uri](Get-HostSite "release").Url).Host
$server = Get-ClientServer
foreach ($name in $Target) {
	if (-not $BuildTargets.Contains($name)) { throw "unknown target: $name ($($BuildTargets.Keys -join ' | '))" }
	$missing = @(Get-Missing $BuildTargets[$name])
	if ($missing.Count) { throw "$name cannot be built here, it needs: $($missing -join '; ')" }
	if ($BuildTargets[$name].Store -and $server -ne $release -and -not $AnyServer) {
		throw "$name is for players, but online_local.tres looks for $server instead of $release. Build the released version with -Source build\release-src, or add -AnyServer for a try."
	}
}

$exe = Find-Godot
$python = (Get-Command python -ErrorAction Stop).Source
$packages = "$project\build\packages"
New-Item -ItemType Directory -Force $packages | Out-Null
# Godot must not import what was built.
if (-not (Test-Path "$packages\.gdignore")) { New-Item -ItemType File "$packages\.gdignore" | Out-Null }
$failed = @()
foreach ($name in $Target) {
	$t = $BuildTargets[$name]
	Write-Output "== ${name}: $($t.Preset), server $server"
	$dir = "$packages\$name"
	if (Test-Path $dir) { Remove-Item $dir -Recurse -Force }
	New-Item -ItemType Directory -Force $dir | Out-Null
	$file = "$dir\$($t.File)"
	$log = "$packages\$name.log"
	# The plain APK is signed with the debug key, a release export would ask for the real one.
	$mode = if ("debug key" -in @($t.Needs)) { "--export-debug" } else { "--export-release" }
	$proc = Start-Process -FilePath $exe -ArgumentList @("--headless", "--path", "`"$src`"", $mode, "`"$($t.Preset)`"", "`"$file`"") -PassThru -NoNewWindow -Wait -RedirectStandardOutput $log -RedirectStandardError "$log.err"
	if ($proc.ExitCode -ne 0 -or -not (Test-Path $file)) {
		Write-Output "export failed (exit $($proc.ExitCode)), see $log.err"
		$failed += $name
		continue
	}
	if ($t.Brotli) {
		& $python "$PSScriptRoot\precompress.py" $dir
		if ($LASTEXITCODE -ne 0) { $failed += $name; continue }
	}
	$what = if ($t.File -like "*.apk" -or $t.File -like "*.aab") { $file } else { $dir }
	$budget = if ($t.Budget) { $t.Budget } else { 0 }
	& $python "$PSScriptRoot\package_check.py" $what --budget-mb $budget
	if ($LASTEXITCODE -ne 0) { $failed += $name; continue }
	if ($t.Zip) {
		$zip = "$packages\$name.zip"
		if (Test-Path $zip) { Remove-Item $zip }
		Compress-Archive -Path "$dir\*" -DestinationPath $zip
		Write-Output ("archive: {0} ({1:N1} MB)" -f $zip, ((Get-Item $zip).Length / 1e6))
	}
	Write-Output "ready: $dir"
}
if ($failed.Count) { Write-Output "FAILED: $($failed -join ', ')"; exit 1 }
