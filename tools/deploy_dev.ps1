<#
.SYNOPSIS
  Deploys the current working folder to the DEV site (https://dev.bluffcards.duckdns.org): web build with
  the dev panel + server module. Same switches as deploy_host.ps1, which does the work.
.EXAMPLE
  .\tools\deploy_dev.ps1
  .\tools\deploy_dev.ps1 -DryRun      # also -SkipWeb, -SkipServer
#>
param([switch]$DryRun, [switch]$SkipWeb, [switch]$SkipServer)
& "$PSScriptRoot\deploy_host.ps1" -Site dev -DryRun:$DryRun -SkipWeb:$SkipWeb -SkipServer:$SkipServer
exit $LASTEXITCODE
