# Security policy

CarePilot handles sensitive health information locally. Please report security
problems privately and do not include real health data, credentials, database
keys, API keys, or unredacted backups.

## Supported versions

CarePilot is a pre-release project. There is no supported production release or
security-update service yet. Security fixes are applied to the `main` branch on
a best-effort basis; forks and independently distributed builds are maintained
by their distributors.

## Reporting a vulnerability

Use GitHub's private vulnerability reporting for this repository:

<https://github.com/flozi00/CarePilot/security/advisories/new>

If that page is unavailable, do not disclose the vulnerability publicly. Use a
private contact method listed on the maintainer's GitHub profile to request a
secure reporting channel without including exploit details.

Include the affected commit or version, platform, prerequisites, impact, and
minimal reproduction steps. Use synthetic data only. If a proof of concept must
contain sensitive material, first ask through the private advisory without
attaching it.

Please do not open a public issue, publish an exploit, or contact users about an
uncoordinated vulnerability. The maintainer will assess reports and coordinate
credit and disclosure when practical, but no response or remediation time is
guaranteed.

## Scope

Examples in scope include unauthorized health-data access, key or credential
exposure, backup-authentication bypass, unsafe database recovery, signature or
rule-pack verification bypass, unintended network transmission, and platform
permission escalation.

Incorrect health advice or a possible medical emergency is not a security
report. Do not rely on the issue tracker for urgent help; contact an appropriate
professional or local emergency service.
