# Security policy

[日本語](SECURITY_ja.md)

## Supported versions

Security fixes are made for the latest release of the plugin only.

| Version | Redmine | Supported |
| --- | --- | --- |
| 7.0.x (latest) | 7.0 or later | Yes |
| Older versions | | No |

## Reporting a vulnerability

**Please do not report a vulnerability in a public issue.**

Report it privately with GitHub's
[private vulnerability reporting](https://github.com/momibun926/redmine_issue_evm/security/advisories/new)
(the **Security** tab of the repository, then **Report a vulnerability**).

Please include:

* the versions of the plugin, Redmine and Ruby;
* what an attacker can do, and the permissions they need (for example, a member without the
  "View EVM" permission);
* the steps to see it.

The plugin is maintained by one person in their spare time, so there is no fixed time for an answer.
The report is answered as soon as possible, and a fixed version is released with a note in the
CHANGELOG once the problem is solved.
