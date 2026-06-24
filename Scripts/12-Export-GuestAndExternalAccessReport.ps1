param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [string]$OutputPath
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath
Connect-GraphFromConfig -Config $config

$root = Get-M365TenantAuditRoot
$baseOutput = if ($OutputPath) { $OutputPath } else { New-AuditRunDirectory -BasePath (Join-Path $root $config.reportOutputPath) -Prefix "GuestAndExternalAccess" }
$reportPath = Ensure-OutputDirectory -Path (Join-Path $baseOutput "GuestAndExternalAccess")

$guests = Get-GraphCollectionAll -Uri "/v1.0/users?`$filter=userType eq 'Guest'&`$select=id,displayName,userPrincipalName,createdDateTime,externalUserState,externalUserStateChangeDateTime,accountEnabled"
$authorizationPolicy = Invoke-GraphRequestJson -Method GET -Uri "/v1.0/policies/authorizationPolicy"
$crossTenantAccessPolicy = Invoke-GraphRequestJson -Method GET -Uri "/v1.0/policies/crossTenantAccessPolicy"
$crossTenantPartners = Get-GraphCollectionAll -Uri "/v1.0/policies/crossTenantAccessPolicy/partners"
$groups = Get-GraphCollectionAll -Uri "/v1.0/groups?`$select=id,displayName,groupTypes,visibility,allowExternalSenders,mailEnabled,securityEnabled"

$guestGroupSummary = New-Object System.Collections.Generic.List[object]
foreach ($group in $groups) {
    $members = Get-GraphCollectionAll -Uri "/v1.0/groups/$($group.id)/members?`$select=id,userPrincipalName,userType,displayName"
    $guestMembers = @($members | Where-Object { $_.userType -eq "Guest" })
    if ($guestMembers.Count -gt 0) {
        [void]$guestGroupSummary.Add([pscustomobject]@{
            groupId             = $group.id
            displayName         = $group.displayName
            visibility          = $group.visibility
            guestMemberCount    = $guestMembers.Count
            groupTypes          = (@($group.groupTypes) -join "; ")
        })
    }
}

$guestSummary = foreach ($guest in $guests) {
    [pscustomobject]@{
        id                           = $guest.id
        displayName                  = $guest.displayName
        userPrincipalName            = $guest.userPrincipalName
        accountEnabled               = $guest.accountEnabled
        createdDateTime              = $guest.createdDateTime
        externalUserState            = $guest.externalUserState
        externalUserStateChangeDateTime = $guest.externalUserStateChangeDateTime
        ageInDays                    = if ($guest.createdDateTime) { [math]::Floor(((Get-Date) - [datetime]$guest.createdDateTime).TotalDays) } else { $null }
    }
}

$summary = [pscustomobject]@{
    guestCount                      = @($guests).Count
    pendingAcceptanceGuestCount     = @($guests | Where-Object { $_.externalUserState -eq "PendingAcceptance" }).Count
    disabledGuestCount              = @($guests | Where-Object { -not $_.accountEnabled }).Count
    staleGuestCountOver90Days       = @($guestSummary | Where-Object { $null -ne $_.ageInDays -and $_.ageInDays -gt 90 }).Count
    guestEnabledGroupsCount         = @($guestGroupSummary).Count
    crossTenantPartnerCount         = @($crossTenantPartners).Count
    allowInvitesFrom                = $authorizationPolicy.allowInvitesFrom
    exportedAt                      = (Get-Date).ToString("s")
}

Write-JsonFile -Path (Join-Path $reportPath "guests.json") -InputObject $guests
Write-JsonFile -Path (Join-Path $reportPath "authorizationPolicy.json") -InputObject $authorizationPolicy
Write-JsonFile -Path (Join-Path $reportPath "crossTenantAccessPolicy.json") -InputObject $crossTenantAccessPolicy
Write-JsonFile -Path (Join-Path $reportPath "crossTenantPartners.json") -InputObject $crossTenantPartners
Write-JsonFile -Path (Join-Path $reportPath "guestEnabledGroups.json") -InputObject $guestGroupSummary
Write-JsonFile -Path (Join-Path $reportPath "summary.json") -InputObject $summary

Write-CsvFile -Path (Join-Path $reportPath "guests.csv") -InputObject @($guestSummary)
Write-CsvFile -Path (Join-Path $reportPath "guestEnabledGroups.csv") -InputObject @($guestGroupSummary)

Write-Host "Guest and external access report exported to $reportPath"
