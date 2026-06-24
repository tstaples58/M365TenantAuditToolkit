param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [string]$OutputPath
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath
Connect-TeamsFromConfig -Config $config

$root = Get-M365TenantAuditRoot
$baseOutput = if ($OutputPath) { $OutputPath } else { New-AuditRunDirectory -BasePath (Join-Path $root $config.reportOutputPath) -Prefix "Teams" }
$reportPath = Ensure-OutputDirectory -Path (Join-Path $baseOutput "Teams")

$teams = Get-Team
$meetingPolicies = Get-CsTeamsMeetingPolicy
$messagingPolicies = Get-CsTeamsMessagingPolicy
$externalAccessPolicies = Get-CsExternalAccessPolicy
$clientPolicies = Get-CsTeamsClientConfiguration

$teamSummary = foreach ($team in $teams) {
    [pscustomobject]@{
        groupId     = $team.GroupId
        displayName = $team.DisplayName
        visibility  = $team.Visibility
        archived    = $team.Archived
        description = $team.Description
    }
}

$summary = [pscustomobject]@{
    teamCount                 = @($teams).Count
    meetingPolicyCount        = @($meetingPolicies).Count
    messagingPolicyCount      = @($messagingPolicies).Count
    externalAccessPolicyCount = @($externalAccessPolicies).Count
    clientPolicyCount         = @($clientPolicies).Count
    exportedAt                = (Get-Date).ToString("s")
}

Write-JsonFile -Path (Join-Path $reportPath "teams.json") -InputObject $teams
Write-JsonFile -Path (Join-Path $reportPath "meetingPolicies.json") -InputObject $meetingPolicies
Write-JsonFile -Path (Join-Path $reportPath "messagingPolicies.json") -InputObject $messagingPolicies
Write-JsonFile -Path (Join-Path $reportPath "externalAccessPolicies.json") -InputObject $externalAccessPolicies
Write-JsonFile -Path (Join-Path $reportPath "clientPolicies.json") -InputObject $clientPolicies
Write-JsonFile -Path (Join-Path $reportPath "summary.json") -InputObject $summary

Write-CsvFile -Path (Join-Path $reportPath "teams.csv") -InputObject @($teamSummary)

Write-Host "Teams report exported to $reportPath"
