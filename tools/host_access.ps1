<#
.SYNOPSIS
  Opens the host, the dev site or (-Site release) the players' one: the Nakama web console through an ssh tunnel, a shell on the host, or a
  shell inside its Nakama container. Every command it runs is printed first as "> ...".

.EXAMPLE
  .\tools\host_access.ps1 -Console       # tunnel 127.0.0.1:7371 (release 7391) -> host console, then the browser
  .\tools\host_access.ps1 -CloseTunnel   # stop that tunnel
  .\tools\host_access.ps1 -Status        # is the tunnel up ("tunnel up <pid> <port>" / "tunnel down")
  .\tools\host_access.ps1 -Shell         # new window: ssh to the host, in /opt/bluffcards/server
  .\tools\host_access.ps1 -Site release -Console
  .\tools\host_access.ps1 -Container     # new window: sh inside the Nakama container on the host

.NOTES
  SSH: the key loaded in the Windows ssh-agent (Windows OpenSSH ssh.exe), as tools/deploy_host.ps1.
  The console listens on the host's 127.0.0.1 only; the tunnel runs hidden in the background
  ("<pid> <port>" in %TEMP%\bluffcards-console-tunnel[-release].txt) until -CloseTunnel or a reboot.
  Console login: NAKAMA_CONSOLE_USERNAME / NAKAMA_CONSOLE_PASSWORD in server/.env of the site on the host.
#>
param(
	[switch]$Console,
	[switch]$CloseTunnel,
	[switch]$Status,
	[switch]$Shell,
	[switch]$Container,
	[ValidateSet("dev", "release")][string]$Site = "dev",
	[string]$Target = "root@62.83.121.142",
	[int]$LocalPort = 0
)

$ErrorActionPreference = "Stop"
$ssh = "$env:SystemRoot\System32\OpenSSH\ssh.exe"
. "$PSScriptRoot\host_sites.ps1"
$place = Get-HostSite $Site
$Remote = $place.Remote
$RemotePort = $place.ConsolePort
if ($LocalPort -eq 0) { $LocalPort = $place.TunnelPort }
$pidFile = Join-Path $env:TEMP "bluffcards-console-tunnel$(if ($Site -ne 'dev') { "-$Site" }).txt"

function Test-Port([int]$port) {
	$client = New-Object Net.Sockets.TcpClient
	try {
		$wait = $client.BeginConnect("127.0.0.1", $port, $null, $null)
		return $wait.AsyncWaitHandle.WaitOne(500) -and $client.Connected
	} catch {
		return $false
	} finally {
		$client.Close()
	}
}

# The running tunnel (@{Id; Port} of its ssh process, saved as "<pid> <port>"), else $null.
function Get-Tunnel {
	if (-not (Test-Path $pidFile)) { return $null }
	$saved = "$(Get-Content $pidFile -TotalCount 1)" -split ' '
	$proc = Get-Process -Id ([int]$saved[0]) -ErrorAction SilentlyContinue
	if ($proc -and $proc.ProcessName -eq "ssh") { return @{ Id = $proc.Id; Port = [int]$saved[1] } }
	return $null
}

# A new console window running one ssh command; it stays open with the exit code when ssh fails.
function Open-Window([string]$title, [string]$remoteCommand) {
	Write-Output "> Start-Process powershell (new window `"$title`"): ssh -t $Target `"$remoteCommand`""
	$quoted = $remoteCommand.Replace("'", "''") # inside a single-quoted PowerShell string
	$text = @"
`$Host.UI.RawUI.WindowTitle = '$title'
& '$ssh' -t $Target '$quoted'
if (`$LASTEXITCODE -ne 0) { Write-Host "ssh exited with code `$LASTEXITCODE"; Read-Host 'Enter to close' | Out-Null }
"@
	$encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($text))
	Start-Process powershell -ArgumentList "-NoProfile", "-EncodedCommand", $encoded | Out-Null
	Write-Output "window opened"
}

if ($Status) {
	$tunnel = Get-Tunnel
	if ($tunnel) { Write-Output "tunnel up $($tunnel.Id) $($tunnel.Port)" } else { Write-Output "tunnel down" }
	exit 0
}

if ($CloseTunnel) {
	$tunnel = Get-Tunnel
	if (-not $tunnel) {
		Write-Output "tunnel down: nothing to stop"
		exit 0
	}
	Write-Output "> Stop-Process -Id $($tunnel.Id)   # ssh -N -L $LocalPort`:127.0.0.1:$RemotePort $Target"
	Stop-Process -Id $tunnel.Id -Force
	Remove-Item $pidFile -ErrorAction SilentlyContinue
	Write-Output "tunnel closed"
	exit 0
}

if ($Console) {
	$tunnel = Get-Tunnel
	if ($tunnel -and (Test-Port $tunnel.Port)) {
		$url = "http://127.0.0.1:$($tunnel.Port)"
		Write-Output "tunnel already up: pid $($tunnel.Id), $url"
	} else {
		$url = "http://127.0.0.1:$LocalPort"
		if (Test-Port $LocalPort) { Write-Output "error: port $LocalPort is taken by another program (pass -LocalPort)"; exit 1 }
		$sshArgs = @("-N", "-L", "$LocalPort`:127.0.0.1:$RemotePort", "-o", "ExitOnForwardFailure=yes", "-o", "ServerAliveInterval=30", "-o", "BatchMode=yes", "-o", "ConnectTimeout=15", $Target)
		Write-Output "> ssh $($sshArgs -join ' ')   # hidden, in the background"
		$proc = Start-Process $ssh -ArgumentList $sshArgs -WindowStyle Hidden -PassThru
		Set-Content $pidFile "$($proc.Id) $LocalPort"
		$deadline = (Get-Date).AddSeconds(20)
		while (-not (Test-Port $LocalPort)) {
			if ($proc.HasExited) { Write-Output "error: ssh exited with code $($proc.ExitCode) (host unreachable or key not in ssh-agent)"; exit 1 }
			if ((Get-Date) -gt $deadline) { Stop-Process -Id $proc.Id -Force; Write-Output "error: tunnel did not open in 20 s"; exit 1 }
			Start-Sleep -Milliseconds 300
		}
		Write-Output "tunnel up: pid $($proc.Id), $url -> $Target 127.0.0.1:$RemotePort"
	}
	Write-Output "> Start-Process $url"
	Start-Process $url
	Write-Output "login: NAKAMA_CONSOLE_USERNAME / NAKAMA_CONSOLE_PASSWORD in $Remote/server/.env on the host"
	exit 0
}

if ($Shell) {
	Open-Window "BluffCards $Site host" "cd $Remote/server && exec `${SHELL:-sh} -l"
	exit 0
}

if ($Container) {
	Open-Window "BluffCards $Site nakama container" "cd $Remote/server && docker compose exec nakama sh"
	exit 0
}

Write-Output "usage: host_access.ps1 -Console | -CloseTunnel | -Status | -Shell | -Container   (Get-Help for details)"
exit 2
