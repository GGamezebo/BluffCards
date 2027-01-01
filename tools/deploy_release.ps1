<#
.SYNOPSIS
  Deploys a COMMITTED version to the RELEASE site (https://bluffcards.duckdns.org): web build without the
  dev panel + server module of the release server. Uncommitted files never get there.
.EXAMPLE
  .\tools\deploy_release.ps1              # the last commit of the current branch
  .\tools\deploy_release.ps1 -Ref v1.0    # a tag, branch or commit
  .\tools\deploy_release.ps1 -DryRun      # also -SkipWeb, -SkipServer
#>
param([string]$Ref = "HEAD", [switch]$DryRun, [switch]$SkipWeb, [switch]$SkipServer)
& "$PSScriptRoot\deploy_host.ps1" -Site release -Ref $Ref -DryRun:$DryRun -SkipWeb:$SkipWeb -SkipServer:$SkipServer
exit $LASTEXITCODE
