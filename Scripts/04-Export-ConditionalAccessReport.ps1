param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [string]$OutputPath
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath
Connect-GraphFromConfig -Config $config

$root = Get-M365TenantAuditRoot
$baseOutput = if ($OutputPath) { $OutputPath } else { New-AuditRunDirectory -BasePath (Join-Path $root $config.reportOutputPath) -Prefix "ConditionalAccess" }
$reportPath = Ensure-OutputDirectory -Path (Join-Path $baseOutput "ConditionalAccess")

$policies = Get-GraphCollectionAll -Uri "/v1.0/identity/conditionalAccess/policies"
$namedLocations = Get-GraphCollectionAll -Uri "/v1.0/identity/conditionalAccess/namedLocations"

$policySummary = foreach ($policy in $policies) {
    [pscustomobject]@{
        id              = $policy.id
        displayName     = $policy.displayName
        state           = $policy.state
        createdDateTime = $policy.createdDateTime
        modifiedDateTime = $policy.modifiedDateTime
    }
}

$summary = [pscustomobject]@{
    policyCount               = @($policies).Count
    enabledPolicyCount        = @($policySummary | Where-Object { $_.state -eq "enabled" }).Count
    reportOnlyPolicyCount     = @($policySummary | Where-Object { $_.state -eq "enabledForReportingButNotEnforced" }).Count
    disabledPolicyCount       = @($policySummary | Where-Object { $_.state -eq "disabled" }).Count
    namedLocationCount        = @($namedLocations).Count
    exportedAt                = (Get-Date).ToString("s")
}

Write-JsonFile -Path (Join-Path $reportPath "policies.json") -InputObject $policies
Write-JsonFile -Path (Join-Path $reportPath "namedLocations.json") -InputObject $namedLocations
Write-JsonFile -Path (Join-Path $reportPath "summary.json") -InputObject $summary

Write-CsvFile -Path (Join-Path $reportPath "policies.csv") -InputObject @($policySummary)

Write-Host "Conditional Access report exported to $reportPath"
