<#
.SYNOPSIS
  Builds the web client and the Nakama module and puts them on one of the two sites of the host
  (tools/host_sites.ps1; people call deploy_dev.ps1 / deploy_release.ps1): web build swapped in with a backup, module replaced and Nakama
  restarted only when it changed, Nakama started when it is down, then a health check.

.EXAMPLE
  .\tools\deploy_host.ps1              # build + deploy web and server to the dev site
  .\tools\deploy_host.ps1 -Site release [-Ref <commit>]   # a committed version to the players' site
  .\tools\deploy_host.ps1 -DryRun      # build and compare with the host, change nothing there
  .\tools\deploy_host.ps1 -SkipWeb     # server module only
  .\tools\deploy_host.ps1 -SkipServer  # web build only

.NOTES
  SSH: root@<host> with the key loaded in the Windows ssh-agent (Windows OpenSSH ssh.exe / scp.exe).
  dev is built from the working folder; release from a clean checkout of -Ref (git worktree
  build/release-src), after the server tests, with the address and client key of the release server, and
  never with dev tools on.
  Host layout: /opt/bluffcards (dev) and /opt/bluffcards-release, each with server (docker compose, Nakama module in nakama/modules/index.js),
  web served by Caddy with precompressed .br/.gz; old builds kept as web.prev-<stamp>.
  Made for a slow uplink: files the host already has are copied there, index.pck goes as a patch against
  the host's one (web_patch.py; needs Python here, else it is sent whole), uploads go in parts with retries.
  Nothing live changes until everything is uploaded.
#>
param(
	[ValidateSet("dev", "release")][string]$Site = "dev",
	# release only: the commit, tag or branch to deploy.
	[string]$Ref = "HEAD",
	[string]$Target = "root@62.83.121.142",
	[string]$Godot = "",
	[switch]$DryRun,
	[switch]$SkipWeb,
	[switch]$SkipServer
)

$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\host_sites.ps1"
$place = Get-HostSite $Site
$Url = $place.Url
$Remote = $place.Remote
# "Web Dev" = the web build with the feature `dev` (dev window, if the server has BC_DEV=1); "Web" = for players.
$Preset = $place.Preset
$container = "$($place.Stack)-nakama"
# What is built: the working folder, for release a clean checkout of $Ref.
$source = $project
$ssh = "$env:SystemRoot\System32\OpenSSH\ssh.exe"
$scp = "$env:SystemRoot\System32\OpenSSH\scp.exe"
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"

function Step($text) { Write-Output "== $text" }

function Remote([string]$script) {
	# Sent base64-encoded on the command line: a PowerShell pipe would add a BOM and CRLF endings.
	$b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes(($script -replace "`r", "")))
	$out = & $ssh -o BatchMode=yes -o ConnectTimeout=15 -o ServerAliveInterval=15 $Target "echo $b64 | base64 -d | sh 2>&1"
	if ($LASTEXITCODE -ne 0) { throw "remote step failed (exit $LASTEXITCODE): $((@($out) | Select-Object -Last 5) -join ' | ')" }
	return $out
}

# One scp run; a hung one is killed, so it holds neither the file nor the line.
function Copy-Scp([string]$from, [string]$to, [int]$timeoutSec) {
	$p = Start-Process -FilePath $scp -ArgumentList @("-o", "BatchMode=yes", "-o", "ConnectTimeout=15", "-o", "ServerAliveInterval=15", "-q", "`"$from`"", "`"$to`"") -PassThru -NoNewWindow
	$null = $p.Handle  # without it ExitCode stays empty
	if (-not $p.WaitForExit($timeoutSec * 1000)) { $p.Kill(); return $false }
	return $p.ExitCode -eq 0
}

# Sends the file in parts: a slow line only takes longer, a broken part is sent again.
function Upload([string]$local, [string]$remotePath) {
	$partSize = 2MB
	$size = (Get-Item $local).Length
	$count = [Math]::Max(1, [Math]::Ceiling($size / $partSize))
	$part = Join-Path $env:TEMP "bluffcards-part-$Site-$stamp"
	$buffer = New-Object byte[] $partSize
	$in = [IO.File]::OpenRead($local)
	try {
		for ($n = 0; $n -lt $count; $n++) {
			$read = $in.Read($buffer, 0, $partSize)
			$out = [IO.File]::Create($part)
			try { $out.Write($buffer, 0, $read) } finally { $out.Dispose() }
			$sent = $false
			for ($try = 0; $try -lt 4 -and -not $sent; $try++) {
				if ($try -gt 0) { Start-Sleep -Seconds 3 }
				$sent = Copy-Scp $part "${Target}:$remotePath.part$n" 240
			}
			if (-not $sent) { throw "upload failed: $local, part $($n + 1) of $count" }
			if ($count -gt 1) { Write-Host "  $($n + 1)/$count" }
		}
	} finally {
		$in.Dispose()
		Remove-Item $part -ErrorAction SilentlyContinue
	}
	Remote @"
set -e
: > "$remotePath"
i=0; while [ `$i -lt $count ]; do cat "$remotePath.part`$i" >> "$remotePath"; rm "$remotePath.part`$i"; i=`$((i+1)); done
echo "$(Md5 $local)  $remotePath" | md5sum -c -
"@ | Out-Null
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
	$path = "$source\online_local.tres"
	$hostName = ([Uri]$Url).Host
	if (-not (Test-Path $path)) {
		throw "online_local.tres is missing: the web build would look for the server on 127.0.0.1. Copy online_local.tres.example and set host = `"$hostName`", port = 443, use_ssl = true, server_key."
	}
	$text = Get-Content $path -Raw
	$clientHost = if ($text -match '(?m)^host\s*=\s*"([^"]*)"') { $Matches[1] } else { "127.0.0.1 (default)" }
	if ($clientHost -ne $hostName) { throw "online_local.tres: host is $clientHost, the web build needs $hostName" }
	if ($text -notmatch '(?m)^use_ssl\s*=\s*true') { throw "online_local.tres: use_ssl must be true, an HTTPS page cannot use ws://" }
}

# Git prints progress to stderr, which must not throw (PowerShell 5.1).
function Git {
	$ErrorActionPreference = "Continue"
	$out = & git.exe -C $project @args 2>&1 | ForEach-Object { "$_" }
	if ($LASTEXITCODE -ne 0) { throw "git $($args -join ' ') failed: $($out -join ' | ')" }
	return $out
}

# The release build never sees the working folder: a checkout of the commit, kept for its import cache.
function Open-ReleaseSource {
	$commit = @(Git rev-parse --verify "$Ref^{commit}")[-1]
	$dir = "$project\build\release-src"
	if (-not (Test-Path "$dir\.git")) {
		Git worktree prune | Out-Null
		Git worktree add --detach --force $dir $commit | Out-Null
	}
	Git -C $dir checkout --detach --force $commit | Out-Null
	Git -C $dir clean -fd | Out-Null
	Write-Output "version: $(Git log -1 --format='%h %s' $commit)"
	if (@(Git status --porcelain).Count -gt 0) { Write-Output "note: uncommitted files of the working folder are not in this version" }
}

# Address and public client key of the release server, straight from the host.
function Write-ReleaseAddress {
	$key = "$(Remote "sed -n 's/^NAKAMA_SERVER_KEY=//p' $Remote/server/.env | tr -d '\r'")".Trim()
	if ($key -notmatch '^[\w-]+$') { throw "no NAKAMA_SERVER_KEY in $Remote/server/.env" }
	$text = (Get-Content "$source\online_local.tres.example" -Raw) -replace '(?m)^(host|port|server_key|use_ssl)\s*=.*\r?\n?', ''
	$text = $text.TrimEnd() + "`nhost = `"$(([Uri]$Url).Host)`"`nport = 443`nserver_key = `"$key`"`nuse_ssl = true`n"
	[IO.File]::WriteAllText("$source\online_local.tres", $text)
}

if ($Site -eq "release") {
	Step "release source"
	Open-ReleaseSource
	$source = "$project\build\release-src"
	$dev = "$(Remote "sed -n 's/^BC_DEV=//p' $Remote/server/.env; docker exec $container printenv BC_DEV 2>/dev/null || true")"
	if ($dev -match '1') { throw "BC_DEV is on at the release server ($Remote/server/.env): players could give themselves chips" }
	if (-not $SkipWeb) { Write-ReleaseAddress }
}
if (-not $SkipWeb) { Assert-ClientAddress }

Step "$Site site: $Url on $Target"
$state = Remote @"
cd $Remote/server && docker compose ps --format '{{.Name}} {{.State}}' | grep nakama || true
started=`$(docker inspect -f '{{.State.StartedAt}}' $container 2>/dev/null) && [ `$(stat -c %Y nakama/modules/index.js) -gt `$(date -d "`$started" +%s) ] && echo "module not loaded"
md5sum nakama/modules/index.js 2>/dev/null | cut -d' ' -f1
"@
$lines = @($state)
$nakamaUp = ($lines | Where-Object { $_ -match "nakama running" }).Count -gt 0
Write-Output "nakama running: $nakamaUp"

# ── Server module ──
$swapModule = $false
# A module newer than the running Nakama was put there by a deploy that broke before the restart.
$restart = ($lines -contains "module not loaded") -and -not $SkipServer
if ($restart) { Write-Output "the module on the host is not loaded yet: Nakama needs a restart" }
if (-not $SkipServer) {
	Step "build server module"
	Push-Location "$source\server\ts"
	try {
		if (-not (Test-Path node_modules)) { npm install --no-audit --no-fund | Out-Null }
		if ($Site -eq "release") {
			$tests = npm test
			if ($LASTEXITCODE -ne 0) { throw "server tests failed: $(($tests | Select-Object -Last 5) -join ' | ')" }
			Write-Output "server tests passed"
		}
		npm run build | Out-Null
		if ($LASTEXITCODE -ne 0) { throw "npm run build failed" }
	} finally { Pop-Location }
	$module = "$source\server\nakama\modules\index.js"
	$localMd5 = Md5 $module
	$remoteMd5 = if ($lines.Count -ge 1) { $lines[-1] } else { "" }
	if ($localMd5 -eq $remoteMd5) {
		Write-Output "module unchanged ($localMd5)"
	} elseif ($DryRun) {
		Write-Output "module would be replaced ($remoteMd5 -> $localMd5) and Nakama restarted"
	} else {
		Step "upload module"
		# Put in place only with the restart below: a failed web step must not leave it there unloaded.
		Upload $module "$Remote/server/nakama/modules/index.js.new"
		$swapModule = $true
		$restart = $true
	}
}

# ── Web build ──
if (-not $SkipWeb) {
	Step "export web"
	$exe = Find-Godot
	New-Item -ItemType Directory -Force "$source\build\web" | Out-Null
	$log = "$source\build\web-export.log"
	if (-not (Test-Path "$source\.godot\imported")) {
		Write-Output "first build of this checkout: importing everything, some minutes"
		Start-Process -FilePath $exe -ArgumentList @("--headless", "--path", "`"$source`"", "--import") -NoNewWindow -Wait -RedirectStandardOutput $log -RedirectStandardError "$log.err"
	}
	$proc = Start-Process -FilePath $exe -ArgumentList @("--headless", "--path", "`"$source`"", "--export-release", "`"$Preset`"", "`"$source\build\web\index.html`"") -PassThru -NoNewWindow -Wait -RedirectStandardOutput $log -RedirectStandardError "$log.err"
	if ($proc.ExitCode -ne 0 -or -not (Test-Path "$source\build\web\index.pck")) { throw "web export failed (exit $($proc.ExitCode)), see $log" }

	$web = "$source\build\web"
	$files = @(Get-ChildItem $web -File | Where-Object { $_.Extension -ne ".import" })
	$onHost = @{}
	foreach ($line in @(Remote "cd $Remote/web && md5sum * || true")) {
		if ($line -match '^([0-9a-f]{32})\s+\*?(.+)$') { $onHost[$Matches[2]] = $Matches[1] }
	}
	$same = @($files | Where-Object { $onHost[$_.Name] -eq (Md5 $_.FullName) } | ForEach-Object Name)
	$send = @($files | Where-Object { $_.Name -notin $same } | ForEach-Object Name)
	Write-Output "already on the host: $($same.Count) files, changed: $($send -join ', ')"

	$up = "/tmp/bluffcards-up-$Site-$stamp"
	$new = "$Remote/web.new-$stamp"
	$tmp = Join-Path $env:TEMP "bluffcards-up-$Site-$stamp"
	New-Item -ItemType Directory -Force $tmp | Out-Null
	try {
		$patched = $false
		$python = Get-Command python -ErrorAction SilentlyContinue
		if ("index.pck" -in $send -and $onHost["index.pck"] -and $python) {
			Step "compare index.pck with the host"
			Remote "mkdir -p $up" | Out-Null
			if (-not (Copy-Scp "$PSScriptRoot\web_patch.py" "${Target}:$up/web_patch.py" 60)) { throw "upload failed: web_patch.py" }
			Remote "python3 $up/web_patch.py sums $Remote/web/index.pck $up/sums" | Out-Null
			if (-not (Copy-Scp "${Target}:$up/sums" "$tmp\sums" 120)) { throw "download failed: sums of index.pck" }
			& $python.Source "$PSScriptRoot\web_patch.py" diff "$tmp\sums" "$web\index.pck" "$tmp\index.pck.patch" | Out-Null
			if ($LASTEXITCODE -ne 0) { throw "web_patch.py diff failed" }
			$patched = $true
			$send = @($send | Where-Object { $_ -ne "index.pck" })
			Write-Output ("index.pck: {0:N1} MB to send of {1:N1} MB" -f ((Get-Item "$tmp\index.pck.patch").Length / 1MB), ((Get-Item "$web\index.pck").Length / 1MB))
		}
		if ($DryRun) {
			Remote "rm -rf $up" | Out-Null
		} else {
			Step "upload web"
			Remote "mkdir -p $up" | Out-Null
			$unpack = ""
			if ($send.Count -gt 0) {
				& tar.exe -czf "$tmp\web.tar.gz" -C $web @send
				if ($LASTEXITCODE -ne 0) { throw "tar failed" }
				Upload "$tmp\web.tar.gz" "$up/web.tar.gz"
				$unpack = "tar -xzf $up/web.tar.gz -C $new"
			}
			$patch = ""
			if ($patched) {
				Upload "$tmp\index.pck.patch" "$up/index.pck.patch"
				$patch = "python3 $up/web_patch.py apply $Remote/web/index.pck $up/index.pck.patch $new/index.pck"
			}
			Step "swap web"
			Remote @"
set -e
trap 'rm -rf $new $up' EXIT
mkdir -p $new
for f in $($same -join ' '); do
  for e in "" .br .gz; do [ ! -f "$Remote/web/`$f`$e" ] || cp -p "$Remote/web/`$f`$e" $new/; done
done
$unpack
$patch
cd $new
for f in *.html *.js *.pck *.wasm; do
  [ -f "`$f" ] || continue
  [ -f "`$f.br" ] && [ -f "`$f.gz" ] && continue
  brotli -q 11 -f -k "`$f"
  gzip -9 -f -k "`$f"
done
chown -R root:root $new && chmod -R u=rwX,go=rX $new
cd $Remote && mv web web.prev-$stamp && mv $new web
"@ | Out-Null
			Write-Output "web swapped in (backup web.prev-$stamp)"
		}
	} finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}

# ── Nakama ──
if (-not $DryRun) {
	if ($swapModule) {
		Remote @"
set -e
cd $Remote/server/nakama/modules
[ ! -f index.js ] || cp index.js index.js.prev-$stamp
mv index.js.new index.js
"@ | Out-Null
	}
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
