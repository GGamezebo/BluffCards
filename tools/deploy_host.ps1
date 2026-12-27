<#
.SYNOPSIS
  Builds the web client and the Nakama module and puts them on the test host
  (https://bluffcards.duckdns.org): web build swapped in with a backup, module replaced and Nakama
  restarted only when it changed, Nakama started when it is down, then a health check.

.EXAMPLE
  .\tools\deploy_host.ps1              # build + deploy web and server
  .\tools\deploy_host.ps1 -DryRun      # build and compare with the host, change nothing there
  .\tools\deploy_host.ps1 -SkipWeb     # server module only
  .\tools\deploy_host.ps1 -SkipServer  # web build only

.NOTES
  SSH: root@<host> with the key loaded in the Windows ssh-agent (Windows OpenSSH ssh.exe / scp.exe).
  Host layout: /opt/bluffcards/server (docker compose, Nakama module in nakama/modules/index.js),
  /opt/bluffcards/web served by Caddy with precompressed .br/.gz; old builds kept as web.prev-<stamp>.
  index.wasm (the Godot engine, ~40 MB) is copied on the host when unchanged instead of uploaded.
#>
param(
	[string]$Target = "root@62.83.121.142",
	[string]$Url = "https://bluffcards.duckdns.org",
	[string]$Remote = "/opt/bluffcards",
	[string]$Godot = "",
	# "Web Dev" = the web build with the feature `dev` (dev window, if the server has BC_DEV=1); "Web" = for players.
	[string]$Preset = "Web Dev",
	[switch]$DryRun,
	[switch]$SkipWeb,
	[switch]$SkipServer
)

$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
$ssh = "$env:SystemRoot\System32\OpenSSH\ssh.exe"
$scp = "$env:SystemRoot\System32\OpenSSH\scp.exe"
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"

function Step($text) { Write-Output "== $text" }

function Remote([string]$script) {
	# Sent base64-encoded on the command line: a PowerShell pipe would add a BOM and CRLF endings.
	$b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes(($script -replace "`r", "")))
	$out = & $ssh -o BatchMode=yes -o ConnectTimeout=15 $Target "echo $b64 | base64 -d | sh 2>&1"
	if ($LASTEXITCODE -ne 0) { throw "remote step failed (exit $LASTEXITCODE)" }
	return $out
}

function Upload([string]$local, [string]$remotePath) {
	$job = Start-Job { param($scp, $src, $dst) & $scp -o BatchMode=yes -q $src $dst; $LASTEXITCODE } -ArgumentList $scp, $local, "${Target}:$remotePath"
	if (-not (Wait-Job $job -Timeout 600)) { Stop-Job $job; throw "upload timed out: $local" }
	$code = Receive-Job $job
	if ($code -ne 0) { throw "upload failed: $local" }
}

function Md5([string]$path) { (Get-FileHash $path -Algorithm MD5).Hash.ToLower() }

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

# The web client takes the server address from online_local.tres (git-ignored). Without it the build
# silently falls back to 127.0.0.1 and no player can connect.
function Assert-ClientAddress {
	$path = "$project\online_local.tres"
	$hostName = ([Uri]$Url).Host
	if (-not (Test-Path $path)) {
		throw "online_local.tres is missing: the web build would look for the server on 127.0.0.1. Copy online_local.tres.example and set host = `"$hostName`", port = 443, use_ssl = true, server_key."
	}
	$text = Get-Content $path -Raw
	$clientHost = if ($text -match '(?m)^host\s*=\s*"([^"]*)"') { $Matches[1] } else { "127.0.0.1 (default)" }
	if ($clientHost -ne $hostName) { throw "online_local.tres: host is $clientHost, the web build needs $hostName" }
	if ($text -notmatch '(?m)^use_ssl\s*=\s*true') { throw "online_local.tres: use_ssl must be true, an HTTPS page cannot use ws://" }
}

if (-not $SkipWeb) { Assert-ClientAddress }

Step "host $Target"
$state = Remote @"
cd $Remote/server && docker compose ps --format '{{.Name}} {{.State}}' | grep nakama || true
md5sum nakama/modules/index.js 2>/dev/null | cut -d' ' -f1
md5sum $Remote/web/index.wasm 2>/dev/null | cut -d' ' -f1
"@
$lines = @($state)
$nakamaUp = ($lines | Where-Object { $_ -match "nakama running" }).Count -gt 0
Write-Output "nakama running: $nakamaUp"

# ── Server module ──
$restart = $false
if (-not $SkipServer) {
	Step "build server module"
	Push-Location "$project\server\ts"
	try {
		if (-not (Test-Path node_modules)) { npm install --no-audit --no-fund | Out-Null }
		npm run build | Out-Null
		if ($LASTEXITCODE -ne 0) { throw "npm run build failed" }
	} finally { Pop-Location }
	$module = "$project\server\nakama\modules\index.js"
	$localMd5 = Md5 $module
	$remoteMd5 = if ($lines.Count -ge 2) { $lines[-2] } else { "" }
	if ($localMd5 -eq $remoteMd5) {
		Write-Output "module unchanged ($localMd5)"
	} elseif ($DryRun) {
		Write-Output "module would be replaced ($remoteMd5 -> $localMd5) and Nakama restarted"
	} else {
		Step "upload module"
		Upload $module "$Remote/server/nakama/modules/index.js.new"
		Remote @"
cd $Remote/server/nakama/modules
cp index.js index.js.prev-$stamp
mv index.js.new index.js
"@ | Out-Null
		$restart = $true
	}
}

# ── Web build ──
if (-not $SkipWeb) {
	Step "export web"
	$exe = Find-Godot
	New-Item -ItemType Directory -Force "$project\build\web" | Out-Null
	$log = "$project\build\web-export.log"
	$proc = Start-Process -FilePath $exe -ArgumentList @("--headless", "--path", "`"$project`"", "--export-release", "`"$Preset`"", "`"$project\build\web\index.html`"") -PassThru -NoNewWindow -Wait -RedirectStandardOutput $log -RedirectStandardError "$log.err"
	if ($proc.ExitCode -ne 0 -or -not (Test-Path "$project\build\web\index.pck")) { throw "web export failed (exit $($proc.ExitCode)), see $log" }

	$web = "$project\build\web"
	$files = Get-ChildItem $web -File | Where-Object { $_.Extension -notin ".import" }
	$wasmSame = (Md5 "$web\index.wasm") -eq $lines[-1]
	Write-Output "index.wasm unchanged: $wasmSame"
	$send = $files | Where-Object { -not ($wasmSame -and $_.Name -eq "index.wasm") }
	if ($DryRun) {
		Write-Output "would upload: $(($send | ForEach-Object Name) -join ', ')"
	} else {
		Step "upload web"
		$tar = Join-Path $env:TEMP "bluffcards-web-$stamp.tar.gz"
		& tar.exe -czf $tar -C $web @($send | ForEach-Object Name)
		if ($LASTEXITCODE -ne 0) { throw "tar failed" }
		try { Upload $tar "/tmp/bluffcards-web.tar.gz" } finally { Remove-Item $tar -ErrorAction SilentlyContinue }
		$keepWasm = if ($wasmSame) { "cp -p $Remote/web/index.wasm $Remote/web/index.wasm.br $Remote/web/index.wasm.gz $Remote/web.new/" } else { "" }
		Remote @"
set -e
rm -rf $Remote/web.new && mkdir -p $Remote/web.new
tar -xzf /tmp/bluffcards-web.tar.gz -C $Remote/web.new && rm /tmp/bluffcards-web.tar.gz
$keepWasm
cd $Remote/web.new
for f in *.html *.js *.pck *.wasm; do
  [ -f "`$f" ] || continue
  [ -f "`$f.br" ] && [ "`$f.br" -nt "`$f" ] && continue
  brotli -q 11 -f -k "`$f"
  gzip -9 -f -k "`$f"
done
chown -R root:root $Remote/web.new && chmod -R u=rwX,go=rX $Remote/web.new
cd $Remote && mv web web.prev-$stamp && mv web.new web
"@ | Out-Null
		Write-Output "web swapped in (backup web.prev-$stamp)"
	}
}

# ── Nakama ──
if (-not $DryRun) {
	if (-not $nakamaUp) {
		Step "start nakama"
		Remote "cd $Remote/server && docker compose up -d" | Out-Null
	} elseif ($restart) {
		Step "restart nakama"
		Remote "cd $Remote/server && docker compose restart nakama" | Out-Null
	}
}

# ── Health ──
Step "health check"
$ok = $false
for ($i = 0; $i -lt 12 -and -not $ok; $i++) {
	try {
		$r = Invoke-WebRequest "$Url/healthcheck" -UseBasicParsing -TimeoutSec 10
		$ok = $r.StatusCode -eq 200
	} catch { Start-Sleep -Seconds 5 }
}
$page = try { (Invoke-WebRequest "$Url/" -UseBasicParsing -TimeoutSec 10).StatusCode } catch { "error" }
Write-Output "healthcheck: $(if ($ok) { 'ok' } else { 'FAILED' }) | web page: $page"
if (-not $ok) { exit 1 }
Write-Output "done$(if ($DryRun) { ' (dry run: nothing changed on the host)' })"
