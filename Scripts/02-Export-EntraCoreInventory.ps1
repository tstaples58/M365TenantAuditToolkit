param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [string]$OutputPath
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath
Connect-GraphFromConfig -Config $config

$root = Get-M365TenantAuditRoot
$baseOutput = if ($OutputPath) { $OutputPath } else { New-AuditRunDirectory -BasePath (Join-Path $root $config.reportOutputPath) -Prefix "EntraCore" }
$reportPath = Ensure-OutputDirectory -Path (Join-Path $baseOutput "EntraCore")

$organization = Invoke-GraphRequestJson -Method GET -Uri "/v1.0/organization"
$domains = Get-GraphCollectionAll -Uri "/v1.0/domains"
$users = Get-GraphCollectionAll -Uri "/v1.0/users?`$select=id,displayName,userPrincipalName,accountEnabled,userType,createdDateTime,onPremisesSyncEnabled"
$groups = Get-GraphCollectionAll -Uri "/v1.0/groups?`$select=id,displayName,mail,mailNickname,securityEnabled,mailEnabled,isAssignableToRole,createdDateTime"
$servicePrincipals = Get-GraphCollectionAll -Uri "/v1.0/servicePrincipals?`$select=id,appId,displayName,servicePrincipalType,accountEnabled,createdDateTime"
$applications = Get-GraphCollectionAll -Uri "/v1.0/applications?`$select=id,appId,displayName,createdDateTime,signInAudience"
$administrativeUnits = Get-GraphCollectionAll -Uri "/v1.0/directory/administrativeUnits"
$roleDefinitions = Get-GraphCollectionAll -Uri "/v1.0/roleManagement/directory/roleDefinitions"
$subscribedSkus = Get-GraphCollectionAll -Uri "/v1.0/subscribedSkus"

$summary = [pscustomobject]@{
    organizationCount       = @($organization.value).Count
    domainCount             = @($domains).Count
    userCount               = @($users).Count
    groupCount              = @($groups).Count
    servicePrincipalCount   = @($servicePrincipals).Count
    applicationCount        = @($applications).Count
    administrativeUnitCount = @($administrativeUnits).Count
    roleDefinitionCount     = @($roleDefinitions).Count
    subscribedSkuCount      = @($subscribedSkus).Count
    exportedAt              = (Get-Date).ToString("s")
  }

Write-JsonFile -Path (Join-Path $reportPath "organization.json") -InputObject $organization
Write-JsonFile -Path (Join-Path $reportPath "domains.json") -InputObject $domains
Write-JsonFile -Path (Join-Path $reportPath "users.json") -InputObject $users
Write-JsonFile -Path (Join-Path $reportPath "groups.json") -InputObject $groups
Write-JsonFile -Path (Join-Path $reportPath "servicePrincipals.json") -InputObject $servicePrincipals
Write-JsonFile -Path (Join-Path $reportPath "applications.json") -InputObject $applications
Write-JsonFile -Path (Join-Path $reportPath "administrativeUnits.json") -InputObject $administrativeUnits
Write-JsonFile -Path (Join-Path $reportPath "roleDefinitions.json") -InputObject $roleDefinitions
Write-JsonFile -Path (Join-Path $reportPath "subscribedSkus.json") -InputObject $subscribedSkus
Write-JsonFile -Path (Join-Path $reportPath "summary.json") -InputObject $summary

Write-CsvFile -Path (Join-Path $reportPath "users.csv") -InputObject @($users)
Write-CsvFile -Path (Join-Path $reportPath "groups.csv") -InputObject @($groups)
Write-CsvFile -Path (Join-Path $reportPath "applications.csv") -InputObject @($applications)

Write-Host "Entra core inventory exported to $reportPath"
