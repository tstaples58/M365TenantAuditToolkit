param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [string]$OutputPath
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath
Connect-ExchangeFromConfig -Config $config

$root = Get-M365TenantAuditRoot
$baseOutput = if ($OutputPath) { $OutputPath } else { New-AuditRunDirectory -BasePath (Join-Path $root $config.reportOutputPath) -Prefix "ExchangeOnline" }
$reportPath = Ensure-OutputDirectory -Path (Join-Path $baseOutput "ExchangeOnline")

$organizationConfig = Get-OrganizationConfig
$acceptedDomains = Get-AcceptedDomain
$transportRules = Get-TransportRule
$remoteDomains = Get-RemoteDomain
$authenticationPolicies = Get-AuthenticationPolicy
$mailboxes = Get-EXOMailbox -ResultSize Unlimited -Properties DisplayName,PrimarySmtpAddress,RecipientTypeDetails,WhenCreated,AuditEnabled,LitigationHoldEnabled,RetentionPolicy

$mailboxSummary = foreach ($mailbox in $mailboxes) {
    [pscustomobject]@{
        displayName           = $mailbox.DisplayName
        primarySmtpAddress    = $mailbox.PrimarySmtpAddress
        recipientTypeDetails  = $mailbox.RecipientTypeDetails
        whenCreated           = $mailbox.WhenCreated
        auditEnabled          = $mailbox.AuditEnabled
        litigationHoldEnabled = $mailbox.LitigationHoldEnabled
        retentionPolicy       = $mailbox.RetentionPolicy
    }
}

$summary = [pscustomobject]@{
    acceptedDomainCount         = @($acceptedDomains).Count
    transportRuleCount          = @($transportRules).Count
    remoteDomainCount           = @($remoteDomains).Count
    authenticationPolicyCount   = @($authenticationPolicies).Count
    mailboxCount                = @($mailboxes).Count
    exportedAt                  = (Get-Date).ToString("s")
}

Write-JsonFile -Path (Join-Path $reportPath "organizationConfig.json") -InputObject $organizationConfig
Write-JsonFile -Path (Join-Path $reportPath "acceptedDomains.json") -InputObject $acceptedDomains
Write-JsonFile -Path (Join-Path $reportPath "transportRules.json") -InputObject $transportRules
Write-JsonFile -Path (Join-Path $reportPath "remoteDomains.json") -InputObject $remoteDomains
Write-JsonFile -Path (Join-Path $reportPath "authenticationPolicies.json") -InputObject $authenticationPolicies
Write-JsonFile -Path (Join-Path $reportPath "mailboxes.json") -InputObject $mailboxes
Write-JsonFile -Path (Join-Path $reportPath "summary.json") -InputObject $summary

Write-CsvFile -Path (Join-Path $reportPath "mailboxes.csv") -InputObject @($mailboxSummary)
Write-CsvFile -Path (Join-Path $reportPath "transportRules.csv") -InputObject @($transportRules)

Write-Host "Exchange Online report exported to $reportPath"
