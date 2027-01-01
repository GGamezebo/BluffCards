# .\tools\analytics.ps1 [-Target dev|release] [-Days 45] [-Json]
param(
    [ValidateSet('local','dev','release')][string]$Target = 'local',
    [ValidateRange(1,365)][int]$Days = 45,
    [string]$SshTarget = 'root@62.83.121.142',
    [switch]$Json
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\host_sites.ps1"
$query = Get-Content (Join-Path $PSScriptRoot 'analytics.sql') -Raw
$command = 'psql -XqAt -U postgres -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 -v days=' + $Days
if ($Target -eq 'local') {
    $result = $query | docker exec -i bluffcards-postgres sh -c $command
} else {
    $result = $query | & "$env:SystemRoot\System32\OpenSSH\ssh.exe" -T -o BatchMode=yes -o ConnectTimeout=15 $SshTarget "docker exec -i $((Get-HostSite $Target).Stack)-postgres sh -c '$command'"
}
if ($LASTEXITCODE -ne 0) { throw 'Analytics query failed' }
$data = ($result -join ' ').Trim()
$report = $data | ConvertFrom-Json
if (!$report.utc) { throw 'Invalid analytics response' }
if ($Json) { Write-Output $data; return }
$dir = Join-Path (Split-Path $PSScriptRoot -Parent) 'build'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$file = Join-Path $dir "analytics-$Target.html"
$template = Get-Content (Join-Path $PSScriptRoot 'analytics.html') -Raw -Encoding utf8
$html = $template.Replace('__DATA__', $data.Replace('<','\u003c')).Replace('__TARGET__',$Target)
[IO.File]::WriteAllText($file,$html,[Text.Encoding]::UTF8)
Write-Output $file
