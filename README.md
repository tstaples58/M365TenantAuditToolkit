# M365 Tenant Audit Toolkit

This folder contains a practical PowerShell toolkit for auditing Microsoft 365 and Entra tenants across core identity, privileged access, Conditional Access, applications, Exchange Online, Teams, SharePoint Online, and licensing.

## What it does

- Connects to Microsoft Graph for Entra and licensing inventory
- Collects privileged role membership and role-assignable group ownership
- Exports Conditional Access policies and named locations
- Flags application and service principal credentials that are expired or nearing expiry
- Audits Exchange Online configuration, transport rules, and mailbox controls
- Exports Teams inventory and core policy objects
- Exports SharePoint Online tenant settings and site inventory
- Produces a timestamped audit output folder with JSON and CSV artifacts

## Layout

- `Config/tenant.sample.json` is the sample configuration you copy and customize
- `Shared/M365TenantAudit.Common.ps1` contains shared connection, Graph, and file helpers
- `Scripts/00-Install-Prereqs.ps1` checks or installs required PowerShell modules
- `Scripts/01-Connect-M365.ps1` lets you validate interactive connections before a full run
- `Scripts/Invoke-M365TenantAudit.ps1` runs the selected audit workloads end to end
- `Output/` stores timestamped audit runs and is ignored by git

## Included audit scripts

- `02-Export-EntraCoreInventory.ps1`
  Exports organization, domains, users, groups, service principals, applications, administrative units, directory role definitions, and subscribed SKUs.
- `03-Export-PrivilegedAccessReport.ps1`
  Exports active directory role membership and role-assignable group ownership.
- `04-Export-ConditionalAccessReport.ps1`
  Exports Conditional Access policies and named locations, plus a simple state summary.
- `05-Export-ApplicationCredentialsReport.ps1`
  Exports app registration and enterprise application credential details with expiry calculations.
- `06-Export-ExchangeOnlineReport.ps1`
  Exports Exchange org config, accepted domains, transport rules, remote domains, auth policies, and mailbox controls.
- `07-Export-TeamsReport.ps1`
  Exports Teams inventory plus meeting, messaging, external access, and client policy objects.
- `08-Export-SharePointReport.ps1`
  Exports SharePoint Online tenant settings and site inventory.
- `09-Export-LicenseAndDomainReport.ps1`
  Exports SKU consumption, licensed-user counts, and verified domain data.

## Prerequisites

- PowerShell 7 is recommended
- An account with enough read access for the workloads you plan to audit
- The following modules:
  - `Microsoft.Graph.Authentication`
  - `Microsoft.Graph`
  - `ExchangeOnlineManagement`
  - `MicrosoftTeams`
  - `PnP.PowerShell`

Install or validate them with:

```powershell
.\Scripts\00-Install-Prereqs.ps1 -InstallMissing
```

## Getting started

1. Copy `Config/tenant.sample.json` to `Config/tenant.json`.
2. Update `tenantId`, `exchangeOrganization`, and `sharePointAdminUrl` for your tenant.
3. Trim the `workloads` array if you only want a subset of reports.
4. Run the module bootstrap script if needed.
5. Run the full audit:

```powershell
.\Scripts\Invoke-M365TenantAudit.ps1 -ConfigPath .\Config\tenant.json
```

6. Review the timestamped folder created under `Output`.

## Running individual reports

You can run any report by itself. Example:

```powershell
.\Scripts\05-Export-ApplicationCredentialsReport.ps1 -ConfigPath .\Config\tenant.json
```

## Notes

- The toolkit uses interactive sign-in flows for Graph, Exchange Online, Teams, and SharePoint Online.
- Some workloads require higher-privilege read roles, such as Security Reader, Global Reader, Exchange Administrator, Teams Administrator, or SharePoint Administrator.
- SharePoint auditing requires the tenant admin URL in the sample config, for example `https://contoso-admin.sharepoint.com`.
- Each workload writes both raw JSON and analyst-friendly CSV files when a flat export makes sense.
- The orchestrator keeps going if one workload fails and records the result in `manifest.json`.
