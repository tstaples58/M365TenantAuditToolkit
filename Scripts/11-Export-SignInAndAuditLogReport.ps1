param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [string]$OutputPath,
    [int]$DaysBack
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath
Connect-GraphFromConfig -Config $config

$root = Get-M365TenantAuditRoot
$baseOutput = if ($OutputPath) { $OutputPath } else { New-AuditRunDirectory -BasePath (Join-Path $root $config.reportOutputPath) -Prefix "SignInAndAuditLogs" }
$reportPath = Ensure-OutputDirectory -Path (Join-Path $baseOutput "SignInAndAuditLogs")

$effectiveDaysBack = Get-ConfiguredDaysBack -Config $config -Override $DaysBack
$since = (Get-Date).AddDays(-1 * $effectiveDaysBack)
$sinceText = ConvertTo-GraphDateTime -Date $since

$signIns = Get-GraphCollectionAll -Uri "/v1.0/auditLogs/signIns?`$filter=createdDateTime ge $sinceText"
$directoryAudits = Get-GraphCollectionAll -Uri "/v1.0/auditLogs/directoryAudits?`$filter=activityDateTime ge $sinceText"
$riskyUsers = Get-GraphCollectionAll -Uri "/v1.0/identityProtection/riskyUsers"
$servicePrincipalSignIns = Get-GraphCollectionAll -Uri "/beta/auditLogs/signIns?`$filter=createdDateTime ge $sinceText and signInEventTypes/any(t:t eq 'servicePrincipal')"

$signInSummary = foreach ($entry in $signIns) {
    [pscustomobject]@{
        createdDateTime    = $entry.createdDateTime
        userPrincipalName  = $entry.userPrincipalName
        appDisplayName     = $entry.appDisplayName
        ipAddress          = $entry.ipAddress
        city               = $entry.location.city
        state              = $entry.location.state
        countryOrRegion    = $entry.location.countryOrRegion
        clientAppUsed      = $entry.clientAppUsed
        conditionalAccessStatus = $entry.conditionalAccessStatus
        riskLevelAggregated = $entry.riskLevelAggregated
        statusCode         = $entry.status.errorCode
        failureReason      = $entry.status.failureReason
    }
}

$directoryAuditSummary = foreach ($entry in $directoryAudits) {
    [pscustomobject]@{
        activityDateTime   = $entry.activityDateTime
        activityDisplayName = $entry.activityDisplayName
        category           = $entry.category
        loggedByService    = $entry.loggedByService
        result             = $entry.result
        initiatedByUser    = $entry.initiatedBy.user.userPrincipalName
        initiatedByApp     = $entry.initiatedBy.app.displayName
        targetResources    = (@($entry.targetResources.displayName) -join "; ")
    }
}

$summary = [pscustomobject]@{
    daysBack                         = $effectiveDaysBack
    signInCount                      = @($signIns).Count
    failedSignInCount                = @($signIns | Where-Object { $_.status.errorCode -ne 0 }).Count
    riskySignInCount                 = @($signIns | Where-Object { $_.riskLevelAggregated -and $_.riskLevelAggregated -ne "none" }).Count
    servicePrincipalSignInCount      = @($servicePrincipalSignIns).Count
    directoryAuditCount              = @($directoryAudits).Count
    roleChangeAuditCount             = @($directoryAudits | Where-Object { $_.activityDisplayName -match "role|member|consent|application" }).Count
    riskyUserCount                   = @($riskyUsers).Count
    exportedAt                       = (Get-Date).ToString("s")
}

Write-JsonFile -Path (Join-Path $reportPath "signIns.json") -InputObject $signIns
Write-JsonFile -Path (Join-Path $reportPath "directoryAudits.json") -InputObject $directoryAudits
Write-JsonFile -Path (Join-Path $reportPath "riskyUsers.json") -InputObject $riskyUsers
Write-JsonFile -Path (Join-Path $reportPath "servicePrincipalSignIns.json") -InputObject $servicePrincipalSignIns
Write-JsonFile -Path (Join-Path $reportPath "summary.json") -InputObject $summary

Write-CsvFile -Path (Join-Path $reportPath "signIns.csv") -InputObject @($signInSummary)
Write-CsvFile -Path (Join-Path $reportPath "directoryAudits.csv") -InputObject @($directoryAuditSummary)

Write-Host "Sign-in and audit log report exported to $reportPath"
