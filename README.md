# M365 Tenant Audit Toolkit

This folder contains a practical PowerShell toolkit for auditing Microsoft 365 and Entra tenants across core identity, privileged access, Conditional Access, applications, Exchange Online, Teams, SharePoint Online, licensing, authentication posture, guest exposure, consent risk, and mailbox delegation.

## What it does

- Connects to Microsoft Graph for Entra and licensing inventory
- Collects privileged role membership and role-assignable group ownership
- Exports Conditional Access policies and named locations
- Flags application and service principal credentials that are expired or nearing expiry
- Audits Exchange Online configuration, transport rules, and mailbox controls
- Exports Teams inventory and core policy objects
- Exports SharePoint Online tenant settings and site inventory
- Audits MFA registration, SSPR readiness, and passwordless posture
- Pulls sign-in and audit log data for the recent analysis window
- Reports on guest accounts, cross-tenant access, and external exposure
- Summarizes admin consent grants and OAuth application risk indicators
- Audits mailbox permissions, send-as access, and forwarding behavior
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
- `10-Export-MfaAndAuthMethodReport.ps1`
  Exports user registration coverage for MFA, SSPR, and passwordless methods.
- `11-Export-SignInAndAuditLogReport.ps1`
  Exports recent sign-ins, risky users, service principal sign-ins, and directory audit activity.
- `12-Export-GuestAndExternalAccessReport.ps1`
  Exports guest accounts, guest-enabled groups, invitation policy, and cross-tenant access settings.
- `13-Export-ConsentAndOAuthAppReport.ps1`
  Exports OAuth2 consent grants, app role assignments, and publisher/permission indicators for app registrations.
- `14-Export-MailboxDelegationAndForwardingReport.ps1`
  Exports mailbox delegation, send-as access, forwarding settings, and forwarding inbox rules.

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
3. Adjust `defaultDaysBack` if you want a different default window for sign-in and audit log analysis.
4. Trim the `workloads` array if you only want a subset of reports.
5. Run the module bootstrap script if needed.
6. Run the full audit:

```powershell
.\Scripts\Invoke-M365TenantAudit.ps1 -ConfigPath .\Config\tenant.json
```

7. Review the timestamped folder created under `Output`.

## Running individual reports

You can run any report by itself. Example:

```powershell
.\Scripts\05-Export-ApplicationCredentialsReport.ps1 -ConfigPath .\Config\tenant.json
```

## Notes

- The toolkit uses interactive sign-in flows for Graph, Exchange Online, Teams, and SharePoint Online.
- Some workloads require higher-privilege read roles, such as Security Reader, Global Reader, Reports Reader, Exchange Administrator, Teams Administrator, or SharePoint Administrator.
- SharePoint auditing requires the tenant admin URL in the sample config, for example `https://contoso-admin.sharepoint.com`.
- Each workload writes both raw JSON and analyst-friendly CSV files when a flat export makes sense.
- The orchestrator keeps going if one workload fails and records the result in `manifest.json`.
- Log, risky-user, and authentication-method reporting depend on Graph permissions such as `AuditLog.Read.All`, `IdentityRiskEvent.Read.All`, and `UserAuthenticationMethod.Read.All`.
- The sign-in and audit log script uses `defaultDaysBack` from the config unless you pass `-DaysBack` directly to the script.
