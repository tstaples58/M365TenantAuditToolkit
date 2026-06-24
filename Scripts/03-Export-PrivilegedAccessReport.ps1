param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [string]$OutputPath
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath
Connect-GraphFromConfig -Config $config

$root = Get-M365TenantAuditRoot
$baseOutput = if ($OutputPath) { $OutputPath } else { New-AuditRunDirectory -BasePath (Join-Path $root $config.reportOutputPath) -Prefix "PrivilegedAccess" }
$reportPath = Ensure-OutputDirectory -Path (Join-Path $baseOutput "PrivilegedAccess")

$directoryRoles = Get-GraphCollectionAll -Uri "/v1.0/directoryRoles"
$roleAssignments = New-Object System.Collections.Generic.List[object]

foreach ($role in $directoryRoles) {
    $members = Get-GraphCollectionAll -Uri "/v1.0/directoryRoles/$($role.id)/members"
    foreach ($member in $members) {
        [void]$roleAssignments.Add([pscustomobject]@{
            roleId               = $role.id
            roleDisplayName      = $role.displayName
            roleDescription      = $role.description
            memberId             = $member.id
            memberDisplayName    = $member.displayName
            memberUserPrincipalName = $member.userPrincipalName
            memberType           = $member.'@odata.type'
        })
    }
}

$roleAssignableGroups = Get-GraphCollectionAll -Uri "/v1.0/groups?`$filter=isAssignableToRole eq true&`$select=id,displayName,description,createdDateTime"
$groupOwners = New-Object System.Collections.Generic.List[object]

foreach ($group in $roleAssignableGroups) {
    $owners = Get-GraphCollectionAll -Uri "/v1.0/groups/$($group.id)/owners"
    foreach ($owner in $owners) {
        [void]$groupOwners.Add([pscustomobject]@{
            groupId                 = $group.id
            groupDisplayName        = $group.displayName
            ownerId                 = $owner.id
            ownerDisplayName        = $owner.displayName
            ownerUserPrincipalName  = $owner.userPrincipalName
            ownerType               = $owner.'@odata.type'
        })
    }
}

$summary = [pscustomobject]@{
    privilegedRoleCount        = @($directoryRoles).Count
    roleAssignmentCount        = @($roleAssignments).Count
    roleAssignableGroupCount   = @($roleAssignableGroups).Count
    roleAssignableGroupOwners  = @($groupOwners).Count
    exportedAt                 = (Get-Date).ToString("s")
}

Write-JsonFile -Path (Join-Path $reportPath "directoryRoles.json") -InputObject $directoryRoles
Write-JsonFile -Path (Join-Path $reportPath "roleAssignments.json") -InputObject $roleAssignments
Write-JsonFile -Path (Join-Path $reportPath "roleAssignableGroups.json") -InputObject $roleAssignableGroups
Write-JsonFile -Path (Join-Path $reportPath "roleAssignableGroupOwners.json") -InputObject $groupOwners
Write-JsonFile -Path (Join-Path $reportPath "summary.json") -InputObject $summary

Write-CsvFile -Path (Join-Path $reportPath "roleAssignments.csv") -InputObject @($roleAssignments)
Write-CsvFile -Path (Join-Path $reportPath "roleAssignableGroupOwners.csv") -InputObject @($groupOwners)

Write-Host "Privileged access report exported to $reportPath"
