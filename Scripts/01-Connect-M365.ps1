param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [switch]$Graph,
    [switch]$ExchangeOnline,
    [switch]$Teams,
    [switch]$SharePoint
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath

if (-not ($Graph -or $ExchangeOnline -or $Teams -or $SharePoint)) {
    $Graph = $true
    $ExchangeOnline = Test-ConfiguredWorkload -Config $config -Name "ExchangeOnline"
    $Teams = Test-ConfiguredWorkload -Config $config -Name "Teams"
    $SharePoint = Test-ConfiguredWorkload -Config $config -Name "SharePoint"
}

if ($Graph) {
    Connect-GraphFromConfig -Config $config
    Write-Host "Connected to Microsoft Graph."
}

if ($ExchangeOnline) {
    Connect-ExchangeFromConfig -Config $config
    Write-Host "Connected to Exchange Online."
}

if ($Teams) {
    Connect-TeamsFromConfig -Config $config
    Write-Host "Connected to Microsoft Teams."
}

if ($SharePoint) {
    Connect-SharePointFromConfig -Config $config
    Write-Host "Connected to SharePoint Online."
}
