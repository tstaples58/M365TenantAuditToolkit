param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [string]$OutputPath
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath
Connect-GraphFromConfig -Config $config

$root = Get-M365TenantAuditRoot
$baseOutput = if ($OutputPath) { $OutputPath } else { New-AuditRunDirectory -BasePath (Join-Path $root $config.reportOutputPath) -Prefix "AppCredentials" }
$reportPath = Ensure-OutputDirectory -Path (Join-Path $baseOutput "AppCredentials")

$applications = Get-GraphCollectionAll -Uri "/v1.0/applications?`$select=id,appId,displayName,passwordCredentials,keyCredentials"
$servicePrincipals = Get-GraphCollectionAll -Uri "/v1.0/servicePrincipals?`$select=id,appId,displayName,passwordCredentials,keyCredentials"
$credentialRows = New-Object System.Collections.Generic.List[object]

foreach ($application in $applications) {
    foreach ($secret in @($application.passwordCredentials)) {
        [void]$credentialRows.Add([pscustomobject]@{
            objectType       = "Application"
            displayName      = $application.displayName
            appId            = $application.appId
            objectId         = $application.id
            credentialType   = "Password"
            keyId            = $secret.keyId
            startDateTime    = $secret.startDateTime
            endDateTime      = $secret.endDateTime
            daysUntilExpiry  = if ($secret.endDateTime) { [math]::Floor(([datetimeoffset]$secret.endDateTime - [datetimeoffset](Get-Date)).TotalDays) } else { $null }
        })
    }

    foreach ($certificate in @($application.keyCredentials)) {
        [void]$credentialRows.Add([pscustomobject]@{
            objectType       = "Application"
            displayName      = $application.displayName
            appId            = $application.appId
            objectId         = $application.id
            credentialType   = "Certificate"
            keyId            = $certificate.keyId
            startDateTime    = $certificate.startDateTime
            endDateTime      = $certificate.endDateTime
            daysUntilExpiry  = if ($certificate.endDateTime) { [math]::Floor(([datetimeoffset]$certificate.endDateTime - [datetimeoffset](Get-Date)).TotalDays) } else { $null }
        })
    }
}

foreach ($servicePrincipal in $servicePrincipals) {
    foreach ($certificate in @($servicePrincipal.keyCredentials)) {
        [void]$credentialRows.Add([pscustomobject]@{
            objectType       = "ServicePrincipal"
            displayName      = $servicePrincipal.displayName
            appId            = $servicePrincipal.appId
            objectId         = $servicePrincipal.id
            credentialType   = "Certificate"
            keyId            = $certificate.keyId
            startDateTime    = $certificate.startDateTime
            endDateTime      = $certificate.endDateTime
            daysUntilExpiry  = if ($certificate.endDateTime) { [math]::Floor(([datetimeoffset]$certificate.endDateTime - [datetimeoffset](Get-Date)).TotalDays) } else { $null }
        })
    }
}

$credentialRows = @($credentialRows | Sort-Object daysUntilExpiry, displayName)
$summary = [pscustomobject]@{
    applicationCount           = @($applications).Count
    servicePrincipalCount      = @($servicePrincipals).Count
    credentialCount            = @($credentialRows).Count
    expiringWithin30DaysCount  = @($credentialRows | Where-Object { $null -ne $_.daysUntilExpiry -and $_.daysUntilExpiry -le 30 }).Count
    expiredCredentialCount     = @($credentialRows | Where-Object { $null -ne $_.daysUntilExpiry -and $_.daysUntilExpiry -lt 0 }).Count
    exportedAt                 = (Get-Date).ToString("s")
}

Write-JsonFile -Path (Join-Path $reportPath "applications.json") -InputObject $applications
Write-JsonFile -Path (Join-Path $reportPath "servicePrincipals.json") -InputObject $servicePrincipals
Write-JsonFile -Path (Join-Path $reportPath "credentials.json") -InputObject $credentialRows
Write-JsonFile -Path (Join-Path $reportPath "summary.json") -InputObject $summary

Write-CsvFile -Path (Join-Path $reportPath "credentials.csv") -InputObject @($credentialRows)

Write-Host "Application credential report exported to $reportPath"
