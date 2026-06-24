param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [string]$OutputPath
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath
Connect-ExchangeFromConfig -Config $config

$root = Get-M365TenantAuditRoot
$baseOutput = if ($OutputPath) { $OutputPath } else { New-AuditRunDirectory -BasePath (Join-Path $root $config.reportOutputPath) -Prefix "MailboxDelegation" }
$reportPath = Ensure-OutputDirectory -Path (Join-Path $baseOutput "MailboxDelegation")

$mailboxes = Get-EXOMailbox -ResultSize Unlimited -Properties DisplayName,PrimarySmtpAddress,RecipientTypeDetails,ForwardingAddress,ForwardingSmtpAddress,DeliverToMailboxAndForward
$delegationRows = New-Object System.Collections.Generic.List[object]
$sendAsRows = New-Object System.Collections.Generic.List[object]
$forwardingRows = New-Object System.Collections.Generic.List[object]
$inboxRuleRows = New-Object System.Collections.Generic.List[object]

foreach ($mailbox in $mailboxes) {
    $mailboxIdentity = $mailbox.PrimarySmtpAddress

    $permissions = Get-EXOMailboxPermission -Identity $mailboxIdentity
    foreach ($permission in $permissions) {
        if ($permission.User -eq "NT AUTHORITY\\SELF" -or $permission.IsInherited) {
            continue
        }

        [void]$delegationRows.Add([pscustomobject]@{
            mailboxDisplayName    = $mailbox.DisplayName
            primarySmtpAddress    = $mailbox.PrimarySmtpAddress
            recipientTypeDetails  = $mailbox.RecipientTypeDetails
            trustee               = $permission.User
            accessRights          = (@($permission.AccessRights) -join "; ")
            deny                  = $permission.Deny
        })
    }

    $recipientPermissions = Get-RecipientPermission -Identity $mailboxIdentity -ErrorAction SilentlyContinue
    foreach ($permission in @($recipientPermissions)) {
        if ($permission.Trustee -eq "NT AUTHORITY\\SELF" -or $permission.IsInherited) {
            continue
        }

        [void]$sendAsRows.Add([pscustomobject]@{
            mailboxDisplayName    = $mailbox.DisplayName
            primarySmtpAddress    = $mailbox.PrimarySmtpAddress
            trustee               = $permission.Trustee
            accessRights          = (@($permission.AccessRights) -join "; ")
        })
    }

    if ($mailbox.ForwardingAddress -or $mailbox.ForwardingSmtpAddress) {
        [void]$forwardingRows.Add([pscustomobject]@{
            mailboxDisplayName       = $mailbox.DisplayName
            primarySmtpAddress       = $mailbox.PrimarySmtpAddress
            recipientTypeDetails     = $mailbox.RecipientTypeDetails
            forwardingAddress        = $mailbox.ForwardingAddress
            forwardingSmtpAddress    = $mailbox.ForwardingSmtpAddress
            deliverToMailboxAndForward = $mailbox.DeliverToMailboxAndForward
        })
    }

    $rules = Get-InboxRule -Mailbox $mailboxIdentity -ErrorAction SilentlyContinue
    foreach ($rule in @($rules)) {
        $hasForwarding = @($rule.ForwardTo).Count -gt 0 -or @($rule.ForwardAsAttachmentTo).Count -gt 0 -or @($rule.RedirectTo).Count -gt 0
        if (-not $hasForwarding) {
            continue
        }

        [void]$inboxRuleRows.Add([pscustomobject]@{
            mailboxDisplayName       = $mailbox.DisplayName
            primarySmtpAddress       = $mailbox.PrimarySmtpAddress
            ruleName                 = $rule.Name
            enabled                  = $rule.Enabled
            forwardTo                = (@($rule.ForwardTo) -join "; ")
            forwardAsAttachmentTo    = (@($rule.ForwardAsAttachmentTo) -join "; ")
            redirectTo               = (@($rule.RedirectTo) -join "; ")
        })
    }
}

$summary = [pscustomobject]@{
    mailboxCount                    = @($mailboxes).Count
    delegatedMailboxCount           = @($delegationRows | Select-Object -ExpandProperty primarySmtpAddress -Unique).Count
    delegationEntryCount            = @($delegationRows).Count
    sendAsEntryCount                = @($sendAsRows).Count
    forwardingMailboxCount          = @($forwardingRows).Count
    inboxRuleForwardingCount        = @($inboxRuleRows).Count
    exportedAt                      = (Get-Date).ToString("s")
}

Write-JsonFile -Path (Join-Path $reportPath "mailboxes.json") -InputObject $mailboxes
Write-JsonFile -Path (Join-Path $reportPath "delegations.json") -InputObject $delegationRows
Write-JsonFile -Path (Join-Path $reportPath "sendAsPermissions.json") -InputObject $sendAsRows
Write-JsonFile -Path (Join-Path $reportPath "forwarding.json") -InputObject $forwardingRows
Write-JsonFile -Path (Join-Path $reportPath "forwardingInboxRules.json") -InputObject $inboxRuleRows
Write-JsonFile -Path (Join-Path $reportPath "summary.json") -InputObject $summary

Write-CsvFile -Path (Join-Path $reportPath "delegations.csv") -InputObject @($delegationRows)
Write-CsvFile -Path (Join-Path $reportPath "sendAsPermissions.csv") -InputObject @($sendAsRows)
Write-CsvFile -Path (Join-Path $reportPath "forwarding.csv") -InputObject @($forwardingRows)
Write-CsvFile -Path (Join-Path $reportPath "forwardingInboxRules.csv") -InputObject @($inboxRuleRows)

Write-Host "Mailbox delegation and forwarding report exported to $reportPath"
