<#
.SYNOPSIS
  Reads and changes the live server settings (server/ts/src/tuning.ts: search time, turn timer,
  pauses, bot delays, reactions, starting chips) of the local Nakama or a site of the host
  (dev | release, tools/host_sites.ps1).
  New tables get the new values at once: no deploy, no restart; running tables keep theirs.

.EXAMPLE
  .\tools\server_settings.ps1                                   # local server: every setting
  .\tools\server_settings.ps1 -Target dev                       # the dev site; release = the players' one
  .\tools\server_settings.ps1 -Target dev -Set searchSec=12,turnSec=25
  .\tools\server_settings.ps1 -Reset searchSec                  # back to the default
  .\tools\server_settings.ps1 -Reset all                        # every setting back to its default
  .\tools\server_settings.ps1 -Json                             # last line = the answer as JSON (manager mod)

.NOTES
  Calls RPC bc_admin_tuning server to server (http_key, no user). Local: curl.exe to
  127.0.0.1:NAKAMA_PORT with the key from server/.env (the compose default when absent).
  Host: ssh, then curl on the host itself with the key from its .env: the key never leaves the
  host and is never printed. Every command is printed first as "> ...".
  The same object is editable in the Nakama console: Storage -> server_config / tuning.
#>
param(
	[ValidateSet("local", "dev", "release")][string]$Target = "local",
	[string]$Set = "",
	[string]$Reset = "",
	[switch]$Json,
	[string]$SshTarget = "root@62.83.121.142"
)

$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\host_sites.ps1"
$Remote = if ($Target -ne "local") { (Get-HostSite $Target).Remote } else { "" }
$ssh = "$env:SystemRoot\System32\OpenSSH\ssh.exe"
$rpc = "bc_admin_tuning"
$inv = [Globalization.CultureInfo]::InvariantCulture

# Fails with a short code; with -Json the last line is {"error": code, "detail": ...}.
function Fail([string]$code, [string]$detail = "") {
	if ($Json) {
		$d = $detail -replace '[\\"]', "'" -replace "[\r\n]+", " "
		Write-Output "{`"error`":`"$code`",`"detail`":`"$d`"}"
	} else {
		Write-Output "error: $code $detail"
	}
	exit 1
}

# -- Request body: {} / {"set":{key:number|null}} / {"reset":true} --
$patch = [ordered]@{}
foreach ($pair in ($Set -split '[,\s]+' | Where-Object { $_ })) {
	if ($pair -notmatch '^([A-Za-z]+)=(-?[0-9]+(\.[0-9]+)?)$') { Fail "bad_argument" "expected key=number: $pair" }
	$patch[$Matches[1]] = ([double]::Parse($Matches[2], $inv)).ToString("R", $inv)
}
$resetAll = $false
foreach ($key in ($Reset -split '[,\s]+' | Where-Object { $_ })) {
	if ($key -eq "all") { $resetAll = $true; continue }
	if ($key -notmatch '^[A-Za-z]+$') { Fail "bad_argument" "expected a setting name: $key" }
	$patch[$key] = "null"
}
if ($resetAll) {
	$body = '{"reset":true}'
} elseif ($patch.Count -gt 0) {
	$body = '{"set":{' + (($patch.Keys | ForEach-Object { "`"$_`":$($patch[$_])" }) -join ",") + '}}'
} else {
	$body = '{}'
}

# -- Call: lines of the answer, the last one = HTTP status --
if ($Target -eq "local") {
	$envFile = Join-Path $project "server\.env"
	$vars = @{}
	if (Test-Path $envFile) {
		foreach ($line in Get-Content $envFile) { if ($line -match '^\s*([A-Z_]+)\s*=\s*(.*?)\s*$') { $vars[$Matches[1]] = $Matches[2] } }
	}
	$key = if ($vars["NAKAMA_HTTP_KEY"]) { $vars["NAKAMA_HTTP_KEY"] } else { "bluffcards_dev_http_key" }
	$port = if ($vars["NAKAMA_PORT"]) { $vars["NAKAMA_PORT"] } else { "7350" }
	$url = "http://127.0.0.1:$port/v2/rpc/$rpc"
	Write-Output "> curl.exe -X POST `"$url`?http_key=<NAKAMA_HTTP_KEY from server/.env>&unwrap`" -d '$body'"
	# Body from a temp file: a PowerShell pipe would add a BOM and CRLF, the server would not parse it
	# and would answer the current settings as if nothing was asked.
	$bodyFile = [IO.Path]::GetTempFileName()
	[IO.File]::WriteAllText($bodyFile, $body) # UTF-8 without BOM
	$ErrorActionPreference = "Continue" # stderr of a native program must not throw (PowerShell 5.1)
	$out = & curl.exe -sS -m 15 -X POST -H "Content-Type: application/json" --data-binary "@$bodyFile" -w "`n%{http_code}" "$url`?http_key=$key&unwrap" 2>&1
	$curlCode = $LASTEXITCODE
	$ErrorActionPreference = "Stop"
	Remove-Item -LiteralPath $bodyFile -ErrorAction SilentlyContinue
} else {
	$script = @'
cd __REMOTE__/server || exit 90
key=$(sed -n 's/^NAKAMA_HTTP_KEY=//p' .env | tr -d '\r')
port=$(sed -n 's/^NAKAMA_PORT=//p' .env | tr -d '\r')
printf '%s' '__BODY__' | curl -sS -m 15 -X POST -H 'Content-Type: application/json' --data-binary @- -w '\n%{http_code}' "http://127.0.0.1:${port:-7350}/v2/rpc/__RPC__?http_key=$key&unwrap"
'@
	$script = $script.Replace("__REMOTE__", $Remote).Replace("__BODY__", $body).Replace("__RPC__", $rpc).Replace("`r", "")
	Write-Output "> ssh $SshTarget `"cd $Remote/server && curl -X POST 'http://127.0.0.1:`$NAKAMA_PORT/v2/rpc/$rpc`?http_key=`$NAKAMA_HTTP_KEY&unwrap' -d '$body'`""
	# Sent base64-encoded on the command line: a PowerShell pipe would add a BOM and CRLF endings.
	$b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($script))
	$ErrorActionPreference = "Continue" # stderr of a native program must not throw (PowerShell 5.1)
	$out = & $ssh -o BatchMode=yes -o ConnectTimeout=15 $SshTarget "echo $b64 | base64 -d | sh" 2>&1
	$curlCode = $LASTEXITCODE
	$ErrorActionPreference = "Stop"
}

$lines = @($out | ForEach-Object { "$_" } | Where-Object { $_ -ne "" })
if ($curlCode -eq 90) { Fail "no_server_dir" "$Remote/server not found on $SshTarget" }
if ($curlCode -eq 255) { Fail "ssh_failed" ($lines -join " ") }
if ($curlCode -eq 7 -or $curlCode -eq 28) { Fail "unreachable" "Nakama does not answer on $Target (is it running?)" }
if ($curlCode -ne 0 -or $lines.Count -lt 1) { Fail "call_failed" "exit $curlCode $($lines -join ' ')" }
$status = $lines[$lines.Count - 1]
$answer = ($lines | Select-Object -First ($lines.Count - 1)) -join ""
if ($status -eq "404") { Fail "rpc_missing" "the server module has no $rpc yet: deploy the module" }
if ($status -eq "401") { Fail "bad_http_key" "Nakama refused the http_key" }
if ($status -ne "200") { Fail "http_$status" $answer }

$data = $answer | ConvertFrom-Json
if ($Json) {
	Write-Output $answer
	if ($data.error) { exit 1 }
	exit 0
}
if ($data.error) { Fail $data.error "key=$($data.key)" }
if ($data.ignored -and $data.ignored.Count -gt 0) { Write-Output "ignored (do not fit): $($data.ignored -join ', ')" }
$group = ""
foreach ($s in $data.settings) {
	if ($s.group -ne $group) { $group = $s.group; Write-Output ""; Write-Output $group }
	$mark = if ($null -ne $s.override) { "  * changed" } else { "" }
	Write-Output ("  {0,-15} {1,8} {2,-2} default {3}, range {4}..{5}  {6}{7}" -f $s.key, $s.value, $s.unit, $s.base, $s.min, $s.max, $s.label, $mark)
}
