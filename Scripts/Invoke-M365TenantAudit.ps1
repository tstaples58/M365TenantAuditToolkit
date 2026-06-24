param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "Config\tenant.sample.json"),
    [string[]]$Workloads
)

. (Join-Path (Split-Path $PSScriptRoot -Parent) "Shared\M365TenantAudit.Common.ps1")

$config = Get-M365TenantAuditConfig -Path $ConfigPath
$root = Get-M365TenantAuditRoot
$baseOutput = Ensure-OutputDirectory -Path (Join-Path $root $config.reportOutputPath)
$runPath = New-AuditRunDirectory -BasePath $baseOutput -Prefix "M365TenantAudit"

$selectedWorkloads = if ($Workloads -and $Workloads.Count -gt 0) {
    $Workloads
}
elseif ($config.workloads) {
    @($config.workloads)
}
else {
    @(
        "EntraCore",
        "PrivilegedAccess",
        "ConditionalAccess",
        "AppCredentials",
        "ExchangeOnline",
        "Teams",
        "SharePoint",
        "LicenseAndDomains",
        "MfaAndAuthMethods",
        "SignInAndAuditLogs",
        "GuestAndExternalAccess",
        "ConsentAndOAuthApps",
        "MailboxDelegation"
    )
}

$scriptMap = @(
    @{ Name = "EntraCore";         Script = "02-Export-EntraCoreInventory.ps1" },
    @{ Name = "PrivilegedAccess";  Script = "03-Export-PrivilegedAccessReport.ps1" },
    @{ Name = "ConditionalAccess"; Script = "04-Export-ConditionalAccessReport.ps1" },
    @{ Name = "AppCredentials";    Script = "05-Export-ApplicationCredentialsReport.ps1" },
    @{ Name = "ExchangeOnline";    Script = "06-Export-ExchangeOnlineReport.ps1" },
    @{ Name = "Teams";             Script = "07-Export-TeamsReport.ps1" },
    @{ Name = "SharePoint";        Script = "08-Export-SharePointReport.ps1" },
    @{ Name = "LicenseAndDomains"; Script = "09-Export-LicenseAndDomainReport.ps1" },
    @{ Name = "MfaAndAuthMethods"; Script = "10-Export-MfaAndAuthMethodReport.ps1" },
    @{ Name = "SignInAndAuditLogs"; Script = "11-Export-SignInAndAuditLogReport.ps1" },
    @{ Name = "GuestAndExternalAccess"; Script = "12-Export-GuestAndExternalAccessReport.ps1" },
    @{ Name = "ConsentAndOAuthApps"; Script = "13-Export-ConsentAndOAuthAppReport.ps1" },
    @{ Name = "MailboxDelegation"; Script = "14-Export-MailboxDelegationAndForwardingReport.ps1" }
)

$manifest = New-Object System.Collections.Generic.List[object]

foreach ($entry in $scriptMap) {
    if ($selectedWorkloads -notcontains $entry.Name) {
        [void]$manifest.Add([pscustomobject]@{
            workload = $entry.Name
            status   = "Skipped"
            finished = (Get-Date).ToString("s")
        })
        continue
    }

    Write-Host "Running workload: $($entry.Name)"

    try {
        & (Join-Path $PSScriptRoot $entry.Script) -ConfigPath $ConfigPath -OutputPath $runPath
        [void]$manifest.Add([pscustomobject]@{
            workload = $entry.Name
            status   = "Completed"
            finished = (Get-Date).ToString("s")
        })
    }
    catch {
        [void]$manifest.Add([pscustomobject]@{
            workload = $entry.Name
            status   = "Failed"
            finished = (Get-Date).ToString("s")
            error    = $_.Exception.Message
        })

        Write-Warning "Workload $($entry.Name) failed: $($_.Exception.Message)"
    }
}

Write-JsonFile -Path (Join-Path $runPath "manifest.json") -InputObject $manifest
Write-CsvFile -Path (Join-Path $runPath "manifest.csv") -InputObject @($manifest)

Write-Host "Audit run finished. Output written to $runPath"
