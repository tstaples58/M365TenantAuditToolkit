param(
    [switch]$InstallMissing
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$modules = @(
    "Microsoft.Graph.Authentication",
    "Microsoft.Graph",
    "ExchangeOnlineManagement",
    "MicrosoftTeams",
    "PnP.PowerShell"
)

foreach ($moduleName in $modules) {
    Ensure-Module -Name $moduleName -InstallMissing:$InstallMissing
    Write-Host "Ready: $moduleName"
}

Write-Host "Prerequisites checked. Re-run with -InstallMissing to install anything missing."
