param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [string]$OutputPath
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath
Connect-GraphFromConfig -Config $config

$root = Get-M365TenantAuditRoot
$baseOutput = if ($OutputPath) { $OutputPath } else { New-AuditRunDirectory -BasePath (Join-Path $root $config.reportOutputPath) -Prefix "LicenseAndDomains" }
$reportPath = Ensure-OutputDirectory -Path (Join-Path $baseOutput "LicenseAndDomains")

$organization = Invoke-GraphRequestJson -Method GET -Uri "/v1.0/organization"
$domains = Get-GraphCollectionAll -Uri "/v1.0/domains"
$subscribedSkus = Get-GraphCollectionAll -Uri "/v1.0/subscribedSkus"
$licensedUsers = Get-GraphCollectionAll -Uri "/v1.0/users?`$select=id,displayName,userPrincipalName,assignedLicenses" | Where-Object { $_.assignedLicenses.Count -gt 0 }

$licenseSummary = foreach ($sku in $subscribedSkus) {
    [pscustomobject]@{
        skuId               = $sku.skuId
        skuPartNumber       = $sku.skuPartNumber
        consumedUnits       = $sku.consumedUnits
        prepaidEnabled      = $sku.prepaidUnits.enabled
        prepaidSuspended    = $sku.prepaidUnits.suspended
        prepaidWarning      = $sku.prepaidUnits.warning
        availableUnits      = $sku.prepaidUnits.enabled - $sku.consumedUnits
    }
}

$licensedUserSummary = foreach ($user in $licensedUsers) {
    [pscustomobject]@{
        displayName        = $user.displayName
        userPrincipalName  = $user.userPrincipalName
        assignedLicenseCount = @($user.assignedLicenses).Count
    }
}

$summary = [pscustomobject]@{
    domainCount          = @($domains).Count
    skuCount             = @($subscribedSkus).Count
    licensedUserCount    = @($licensedUsers).Count
    exportedAt           = (Get-Date).ToString("s")
}

Write-JsonFile -Path (Join-Path $reportPath "organization.json") -InputObject $organization
Write-JsonFile -Path (Join-Path $reportPath "domains.json") -InputObject $domains
Write-JsonFile -Path (Join-Path $reportPath "subscribedSkus.json") -InputObject $subscribedSkus
Write-JsonFile -Path (Join-Path $reportPath "licensedUsers.json") -InputObject $licensedUsers
Write-JsonFile -Path (Join-Path $reportPath "summary.json") -InputObject $summary

Write-CsvFile -Path (Join-Path $reportPath "licenseSummary.csv") -InputObject @($licenseSummary)
Write-CsvFile -Path (Join-Path $reportPath "licensedUsers.csv") -InputObject @($licensedUserSummary)

Write-Host "License and domain report exported to $reportPath"
