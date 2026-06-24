Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Get-M365TenantAuditRoot {
    if ($PSScriptRoot) {
        return (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
    }

    return (Get-Location).Path
}

function Get-M365TenantAuditConfig {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Config file not found: $Path"
    }

    return (Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json)
}

function Ensure-Module {
    param(
        [Parameter(Mandatory)]
        [string]$Name,
        [string]$MinimumVersion,
        [switch]$InstallMissing,
        [string]$Scope = "CurrentUser"
    )

    $module = Get-Module -ListAvailable -Name $Name | Sort-Object Version -Descending | Select-Object -First 1
    if (-not $module) {
        if (-not $InstallMissing) {
            throw "Module not found: $Name. Re-run with -InstallMissing or install it manually."
        }

        Install-Module -Name $Name -Scope $Scope -Force -AllowClobber
        return
    }

    if ($MinimumVersion -and ([version]$module.Version -lt [version]$MinimumVersion)) {
        if (-not $InstallMissing) {
            throw "Module $Name is too old ($($module.Version)); need $MinimumVersion or newer."
        }

        Install-Module -Name $Name -Scope $Scope -Force -AllowClobber -MinimumVersion $MinimumVersion
    }
}

function Import-M365TenantAuditPrereqs {
    param(
        [switch]$InstallMissing,
        [switch]$Graph,
        [switch]$ExchangeOnline,
        [switch]$Teams,
        [switch]$SharePoint
    )

    if ($Graph) {
        Ensure-Module -Name "Microsoft.Graph.Authentication" -InstallMissing:$InstallMissing
        Ensure-Module -Name "Microsoft.Graph" -InstallMissing:$InstallMissing
    }

    if ($ExchangeOnline) {
        Ensure-Module -Name "ExchangeOnlineManagement" -InstallMissing:$InstallMissing
    }

    if ($Teams) {
        Ensure-Module -Name "MicrosoftTeams" -InstallMissing:$InstallMissing
    }

    if ($SharePoint) {
        Ensure-Module -Name "PnP.PowerShell" -InstallMissing:$InstallMissing
    }
}

function Ensure-OutputDirectory {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        New-Item -ItemType Directory -Path $Path | Out-Null
    }

    return (Resolve-Path -LiteralPath $Path).Path
}

function New-AuditRunDirectory {
    param(
        [Parameter(Mandatory)]
        [string]$BasePath,

        [string]$Prefix = "AuditRun"
    )

    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $runPath = Join-Path $BasePath "$Prefix-$stamp"
    return Ensure-OutputDirectory -Path $runPath
}

function Write-JsonFile {
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [object]$InputObject
    )

    $InputObject | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $Path
}

function Write-CsvFile {
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [object[]]$InputObject
    )

    if ($null -eq $InputObject -or $InputObject.Count -eq 0) {
        @() | Export-Csv -NoTypeInformation -LiteralPath $Path
        return
    }

    $InputObject | Export-Csv -NoTypeInformation -LiteralPath $Path
}

function Connect-GraphFromConfig {
    param(
        [Parameter(Mandatory)]
        [object]$Config
    )

    Import-M365TenantAuditPrereqs -Graph

    $context = Get-MgContext -ErrorAction SilentlyContinue
    if ($context) {
        return
    }

    $scopes = if ($Config.graphScopes) {
        @($Config.graphScopes)
    }
    else {
        @(
            "Application.Read.All",
            "AppRoleAssignment.Read.All",
            "AuditLog.Read.All",
            "DelegatedPermissionGrant.Read.All",
            "Directory.Read.All",
            "Domain.Read.All",
            "Group.Read.All",
            "IdentityRiskEvent.Read.All",
            "Organization.Read.All",
            "Policy.Read.All",
            "RoleManagement.Read.Directory",
            "User.Read.All",
            "UserAuthenticationMethod.Read.All"
        )
    }

    $connectParams = @{
        Scopes    = $scopes
        NoWelcome = $true
    }

    if ($Config.tenantId) {
        $connectParams.TenantId = $Config.tenantId
    }

    Connect-MgGraph @connectParams | Out-Null
}

function Connect-ExchangeFromConfig {
    param(
        [Parameter(Mandatory)]
        [object]$Config
    )

    Import-M365TenantAuditPrereqs -ExchangeOnline

    $existing = Get-ConnectionInformation -ErrorAction SilentlyContinue
    if ($existing) {
        return
    }

    $params = @{
        ShowBanner = $false
    }

    if ($Config.exchangeOrganization) {
        $params.Organization = $Config.exchangeOrganization
    }

    Connect-ExchangeOnline @params | Out-Null
}

function Connect-TeamsFromConfig {
    param(
        [Parameter(Mandatory)]
        [object]$Config
    )

    Import-M365TenantAuditPrereqs -Teams

    try {
        $null = Get-CsTenant -ErrorAction Stop
        return
    }
    catch {
    }

    Connect-MicrosoftTeams -TenantId $Config.tenantId | Out-Null
}

function Connect-SharePointFromConfig {
    param(
        [Parameter(Mandatory)]
        [object]$Config
    )

    if (-not $Config.sharePointAdminUrl) {
        throw "sharePointAdminUrl is required in the config for SharePoint reporting."
    }

    Import-M365TenantAuditPrereqs -SharePoint
    Connect-PnPOnline -Url $Config.sharePointAdminUrl -Interactive
}

function Invoke-GraphRequestJson {
    param(
        [Parameter(Mandatory)]
        [ValidateSet("GET", "POST", "PATCH", "PUT", "DELETE")]
        [string]$Method,

        [Parameter(Mandatory)]
        [string]$Uri,

        [object]$Body
    )

    $params = @{
        Method = $Method
        Uri    = $Uri
    }

    if ($PSBoundParameters.ContainsKey("Body")) {
        $params.Body = ($Body | ConvertTo-Json -Depth 20)
        $params.ContentType = "application/json"
    }

    return Invoke-MgGraphRequest @params
}

function Get-GraphCollectionAll {
    param(
        [Parameter(Mandatory)]
        [string]$Uri
    )

    $items = New-Object System.Collections.Generic.List[object]
    $next = $Uri

    while ($next) {
        $response = Invoke-MgGraphRequest -Method GET -Uri $next

        if ($response.value) {
            foreach ($item in $response.value) {
                [void]$items.Add($item)
            }
        }
        elseif ($response -is [System.Array]) {
            foreach ($item in $response) {
                [void]$items.Add($item)
            }
        }

        $next = $response.'@odata.nextLink'
    }

    return $items
}

function Test-ConfiguredWorkload {
    param(
        [Parameter(Mandatory)]
        [object]$Config,

        [Parameter(Mandatory)]
        [string]$Name
    )

    if (-not $Config.workloads) {
        return $true
    }

    return @($Config.workloads) -contains $Name
}

function Get-ConfiguredDaysBack {
    param(
        [Parameter(Mandatory)]
        [object]$Config,

        [int]$Override
    )

    if ($PSBoundParameters.ContainsKey("Override") -and $Override -gt 0) {
        return $Override
    }

    if ($Config.PSObject.Properties.Name -contains "defaultDaysBack" -and $Config.defaultDaysBack -gt 0) {
        return [int]$Config.defaultDaysBack
    }

    return 30
}

function ConvertTo-GraphDateTime {
    param(
        [Parameter(Mandatory)]
        [datetime]$Date
    )

    return $Date.ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
}
