param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [string]$OutputPath
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath
Connect-SharePointFromConfig -Config $config

$root = Get-M365TenantAuditRoot
$baseOutput = if ($OutputPath) { $OutputPath } else { New-AuditRunDirectory -BasePath (Join-Path $root $config.reportOutputPath) -Prefix "SharePoint" }
$reportPath = Ensure-OutputDirectory -Path (Join-Path $baseOutput "SharePoint")

$tenantSettings = Get-PnPTenant
$sites = Get-PnPTenantSite

$siteSummary = foreach ($site in $sites) {
    [pscustomobject]@{
        title                  = $site.Title
        url                    = $site.Url
        template               = $site.Template
        owner                  = $site.Owner
        storageUsageCurrent    = $site.StorageUsageCurrent
        storageQuota           = $site.StorageQuota
        sharingCapability      = $site.SharingCapability
        isTeamsConnected       = $site.IsTeamsConnected
    }
}

$summary = [pscustomobject]@{
    siteCount          = @($sites).Count
    exportedAt         = (Get-Date).ToString("s")
}

Write-JsonFile -Path (Join-Path $reportPath "tenantSettings.json") -InputObject $tenantSettings
Write-JsonFile -Path (Join-Path $reportPath "sites.json") -InputObject $sites
Write-JsonFile -Path (Join-Path $reportPath "summary.json") -InputObject $summary

Write-CsvFile -Path (Join-Path $reportPath "sites.csv") -InputObject @($siteSummary)

Write-Host "SharePoint report exported to $reportPath"
