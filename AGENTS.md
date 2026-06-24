# AGENTS.md

## Project goal

This repository contains a PowerShell 7 toolkit for auditing Microsoft 365 and Entra tenants using Microsoft Graph, Exchange Online PowerShell, Microsoft Teams PowerShell, and PnP.PowerShell.

## Rules

- Use PowerShell 7 compatible syntax.
- Prefer read-only audit operations.
- Do not make tenant changes from this repository.
- Do not commit tenant IDs, real domains, user exports, mailbox exports, credential reports, reports, logs, or secrets.
- Keep sample config generic.
- Store real tenant config in Config/tenant.json or Config/*.local.json.
- Output should go under Output/ and remain ignored.
- Use structured JSON and CSV exports.
- Workloads should fail gracefully and allow the orchestrator to continue.
- Avoid deprecated AzureAD/MSOnline modules.