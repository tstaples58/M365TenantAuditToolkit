param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [string]$OutputPath
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath
Connect-GraphFromConfig -Config $config

$root = Get-M365TenantAuditRoot
$baseOutput = if ($OutputPath) { $OutputPath } else { New-AuditRunDirectory -BasePath (Join-Path $root $config.reportOutputPath) -Prefix "MfaAndAuthMethods" }
$reportPath = Ensure-OutputDirectory -Path (Join-Path $baseOutput "MfaAndAuthMethods")

$registrationDetails = Get-GraphCollectionAll -Uri "/beta/reports/authenticationMethods/userRegistrationDetails"
$users = Get-GraphCollectionAll -Uri "/v1.0/users?`$select=id,displayName,userPrincipalName,userType,accountEnabled"
$userLookup = @{}
foreach ($user in $users) {
    $userLookup[$user.id] = $user
}

$methodRows = New-Object System.Collections.Generic.List[object]

foreach ($detail in $registrationDetails) {
    $resolvedUser = $null
    if ($detail.id -and $userLookup.ContainsKey($detail.id)) {
        $resolvedUser = $userLookup[$detail.id]
    }

    [void]$methodRows.Add([pscustomobject]@{
        id                                   = $detail.id
        userPrincipalName                    = if ($detail.userPrincipalName) { $detail.userPrincipalName } else { $resolvedUser.userPrincipalName }
        displayName                          = if ($detail.userDisplayName) { $detail.userDisplayName } else { $resolvedUser.displayName }
        userType                             = if ($resolvedUser) { $resolvedUser.userType } else { $null }
        accountEnabled                       = if ($resolvedUser) { $resolvedUser.accountEnabled } else { $null }
        isAdmin                              = $detail.isAdmin
        isMfaCapable                         = $detail.isMfaCapable
        isMfaRegistered                      = $detail.isMfaRegistered
        isPasswordlessCapable                = $detail.isPasswordlessCapable
        isSsprCapable                        = $detail.isSsprCapable
        isSsprEnabled                        = $detail.isSsprEnabled
        isSsprRegistered                     = $detail.isSsprRegistered
        systemPreferredAuthenticationMethods = (@($detail.systemPreferredAuthenticationMethods) -join "; ")
        methodsRegistered                    = (@($detail.methodsRegistered) -join "; ")
    })
}

$summary = [pscustomobject]@{
    userCount                        = @($methodRows).Count
    adminCount                       = @($methodRows | Where-Object { $_.isAdmin }).Count
    mfaCapableCount                  = @($methodRows | Where-Object { $_.isMfaCapable }).Count
    mfaRegisteredCount               = @($methodRows | Where-Object { $_.isMfaRegistered }).Count
    passwordlessCapableCount         = @($methodRows | Where-Object { $_.isPasswordlessCapable }).Count
    ssprRegisteredCount              = @($methodRows | Where-Object { $_.isSsprRegistered }).Count
    adminMissingMfaCount             = @($methodRows | Where-Object { $_.isAdmin -and -not $_.isMfaRegistered }).Count
    enabledUsersMissingMfaCount      = @($methodRows | Where-Object { $_.accountEnabled -and -not $_.isMfaRegistered }).Count
    enabledUsersMissingPasswordlessCount = @($methodRows | Where-Object { $_.accountEnabled -and -not $_.isPasswordlessCapable }).Count
    exportedAt                       = (Get-Date).ToString("s")
}

Write-JsonFile -Path (Join-Path $reportPath "userRegistrationDetails.json") -InputObject $registrationDetails
Write-JsonFile -Path (Join-Path $reportPath "users.json") -InputObject $users
Write-JsonFile -Path (Join-Path $reportPath "summary.json") -InputObject $summary

Write-CsvFile -Path (Join-Path $reportPath "userRegistrationDetails.csv") -InputObject @($methodRows)

Write-Host "MFA and authentication method report exported to $reportPath"
