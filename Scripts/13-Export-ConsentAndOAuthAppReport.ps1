param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [string]$OutputPath
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath
Connect-GraphFromConfig -Config $config

$root = Get-M365TenantAuditRoot
$baseOutput = if ($OutputPath) { $OutputPath } else { New-AuditRunDirectory -BasePath (Join-Path $root $config.reportOutputPath) -Prefix "ConsentAndOAuthApps" }
$reportPath = Ensure-OutputDirectory -Path (Join-Path $baseOutput "ConsentAndOAuthApps")

$applications = Get-GraphCollectionAll -Uri "/v1.0/applications?`$select=id,appId,displayName,signInAudience,publisherDomain,verifiedPublisher,requiredResourceAccess,createdDateTime"
$servicePrincipals = Get-GraphCollectionAll -Uri "/v1.0/servicePrincipals?`$select=id,appId,displayName,servicePrincipalType,publisherName,appOwnerOrganizationId,homepage,accountEnabled"
$oauth2PermissionGrants = Get-GraphCollectionAll -Uri "/v1.0/oauth2PermissionGrants"
$appRoleAssignments = Get-GraphCollectionAll -Uri "/v1.0/servicePrincipals?`$select=id,appId,displayName"

$spLookup = @{}
foreach ($sp in $servicePrincipals) {
    $spLookup[$sp.id] = $sp
}

$appLookup = @{}
foreach ($app in $applications) {
    $appLookup[$app.appId] = $app
}

$consentRows = New-Object System.Collections.Generic.List[object]
foreach ($grant in $oauth2PermissionGrants) {
    $clientSp = $null
    $resourceSp = $null
    if ($grant.clientId -and $spLookup.ContainsKey($grant.clientId)) {
        $clientSp = $spLookup[$grant.clientId]
    }
    if ($grant.resourceId -and $spLookup.ContainsKey($grant.resourceId)) {
        $resourceSp = $spLookup[$grant.resourceId]
    }

    [void]$consentRows.Add([pscustomobject]@{
        consentType           = $grant.consentType
        principalId           = $grant.principalId
        clientId              = $grant.clientId
        clientDisplayName     = if ($clientSp) { $clientSp.displayName } else { $null }
        clientPublisher       = if ($clientSp) { $clientSp.publisherName } else { $null }
        resourceId            = $grant.resourceId
        resourceDisplayName   = if ($resourceSp) { $resourceSp.displayName } else { $null }
        scope                 = $grant.scope
        principalDisplayName  = $grant.principalDisplayName
    })
}

$appRoleAssignmentRows = New-Object System.Collections.Generic.List[object]
foreach ($sp in $appRoleAssignments) {
    $assignments = Get-GraphCollectionAll -Uri "/v1.0/servicePrincipals/$($sp.id)/appRoleAssignedTo"
    foreach ($assignment in $assignments) {
        [void]$appRoleAssignmentRows.Add([pscustomobject]@{
            servicePrincipalId      = $sp.id
            servicePrincipalName    = $sp.displayName
            servicePrincipalAppId   = $sp.appId
            principalDisplayName    = $assignment.principalDisplayName
            principalType           = $assignment.principalType
            resourceDisplayName     = $assignment.resourceDisplayName
            appRoleId               = $assignment.appRoleId
        })
    }
}

$applicationSummary = foreach ($app in $applications) {
    [pscustomobject]@{
        displayName              = $app.displayName
        appId                    = $app.appId
        createdDateTime          = $app.createdDateTime
        signInAudience           = $app.signInAudience
        publisherDomain          = $app.publisherDomain
        verifiedPublisher        = $app.verifiedPublisher.displayName
        verifiedPublisherId      = $app.verifiedPublisher.verifiedPublisherId
        requiredResourceCount    = @($app.requiredResourceAccess).Count
        highPrivilegeScopeHint   = @($app.requiredResourceAccess.resourceAccess | Where-Object { $_.type -eq "Role" }).Count
    }
}

$summary = [pscustomobject]@{
    applicationCount                 = @($applications).Count
    servicePrincipalCount            = @($servicePrincipals).Count
    oauth2PermissionGrantCount       = @($oauth2PermissionGrants).Count
    appRoleAssignmentCount           = @($appRoleAssignmentRows).Count
    unverifiedPublisherAppCount      = @($applicationSummary | Where-Object { -not $_.verifiedPublisher }).Count
    appWithAppRolesRequestedCount    = @($applicationSummary | Where-Object { $_.highPrivilegeScopeHint -gt 0 }).Count
    tenantWideAdminConsentCount      = @($consentRows | Where-Object { $_.consentType -eq "AllPrincipals" }).Count
    exportedAt                       = (Get-Date).ToString("s")
}

Write-JsonFile -Path (Join-Path $reportPath "applications.json") -InputObject $applications
Write-JsonFile -Path (Join-Path $reportPath "servicePrincipals.json") -InputObject $servicePrincipals
Write-JsonFile -Path (Join-Path $reportPath "oauth2PermissionGrants.json") -InputObject $oauth2PermissionGrants
Write-JsonFile -Path (Join-Path $reportPath "appRoleAssignments.json") -InputObject $appRoleAssignmentRows
Write-JsonFile -Path (Join-Path $reportPath "summary.json") -InputObject $summary

Write-CsvFile -Path (Join-Path $reportPath "applicationSummary.csv") -InputObject @($applicationSummary)
Write-CsvFile -Path (Join-Path $reportPath "oauth2PermissionGrants.csv") -InputObject @($consentRows)
Write-CsvFile -Path (Join-Path $reportPath "appRoleAssignments.csv") -InputObject @($appRoleAssignmentRows)

Write-Host "Consent and OAuth application report exported to $reportPath"
