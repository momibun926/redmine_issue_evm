# Redmine Issue EVM

[![Tests](https://github.com/momibun926/redmine_issue_evm/actions/workflows/tests.yml/badge.svg?branch=master&event=push)](https://github.com/momibun926/redmine_issue_evm/actions/workflows/tests.yml)
[![Latest Release](https://img.shields.io/github/v/release/momibun926/redmine_issue_evm)](https://github.com/momibun926/redmine_issue_evm/releases)
[![Redmine](https://img.shields.io/badge/Redmine-7.x-B32024?logo=redmine&logoColor=white)](https://www.redmine.org/)
[![License](https://img.shields.io/github/license/momibun926/redmine_issue_evm)](LICENSE)
[![Rate at redmine.org](https://img.shields.io/badge/rate%20at-redmine.org-blue.svg?style=flat)](https://www.redmine.org/plugins/redmine_issue_evm)
[![Screenshots](https://img.shields.io/badge/Demo-Screenshots-2ea44f?logo=github)](#screenshots)

[English](README.md) | [日本語](README_ja.md)

**Is the project on schedule? Is it within budget? When will it finish?**

A Redmine 7 plugin that visualizes project progress and cost performance using Earned Value Management (EVM) metrics, charts, and color-coded status indicators. It works from what you already enter in Redmine: the start date, due date, estimated time and spent time of the issues.

![The main page: the plan, and the status against it](./images/screenshot_main1.png "Main page")

# What you can see

* **Behind or over budget, at a glance** - SV, CV, SPI, CPI and CR are judged by color, symbol and text ("On track", "Slightly behind", "Over budget"). You set the thresholds, and there are color schemes for color vision deficiency and monochrome.
* **The problems that the totals hide** - an issue that is late can be offset by one that is ahead. The plugin counts the overdue, not started and over-estimate issues on their own and lists them.
* **Where the delay comes from** - compare the versions, assignees, parent issues and trackers with the same indicators.
* **How it will end** - the forecast of the total hours (EAC) and of the finish date, and the delay in days (Earned Schedule).
* **How the plan has changed** - record a baseline and see the added hours, the moved due date and the changed issues.

You also get project reports with the EVM values, a summary on the project overview page, CSV export and a [REST API](docs/en/rest-api.md). Public holidays and the non-working days of Redmine can be left out of the calculation.

The pages are in English, Japanese, Chinese, Czech, Spanish and Portuguese.

# Screenshots

**The trend and the forecast**
![The EVM chart: PV, EV and AC with the forecast](./images/screenshot_main2.png "EVM chart")

**The issues over their estimate**
![The list of the issues over their estimate](./images/screenshot_overrun.png "Issues over estimate")

**By assignee**
![The EVM values of each assignee](./images/screenshot_assignee.png "Assignees")

<details>
<summary><b>More screenshots</b></summary>

**Performance chart**
![Performance chart](./images/screenshot_main3.png "Performance chart")

**EVM values**
![EVM values](./images/screenshot_main4.png "EVM values")

**Explanation of the terms (dialog)**
![Explanation of the terms (dialog)](./images/screenshot_explanation.png "Explanation of the terms (dialog)")

**Issues not started or not finished**
![Issues not started or not finished](./images/screenshot_main5.png "Issues not started or not finished")

**Versions**
![Versions](./images/screenshot_version.png "Versions")

**Parent issues**
![Parent issues](./images/screenshot_parent_issue.png "Parent issues")

**Trackers**
![Trackers](./images/screenshot_tracker.png "Trackers")

**Create baseline**
![Create baseline](./images/screenshot_new_baseline.png "Create baseline")

**Baseline history**
![Baseline history](./images/screenshot_history_baseline.png "Baseline history")

**Common setting**
![Common setting](./images/screenshot_common_setting.png "Common setting")

</details>

# Requirements

* Plugin version: 7.0.8
* **Redmine 7.0 or later.** The plugin uses the features of Redmine 7 (for example, the SVG icons) and does not work with earlier versions.
* For Redmine 5 or 6, use version 6.0.2 (the [redmine6](https://github.com/momibun926/redmine_issue_evm/tree/redmine6) branch).

# Installation

**If you upgrade from an earlier version, read [Upgrading](docs/en/upgrading.md) first.** 7.0.8 fixes a security problem, has two migrations and changes some EVM values.

(1) Get the plugin source

**Zip file**

* Download the zip file.
* Create a folder named `redmine_issue_evm` under `[redmine_root]/plugins/`.
* Extract the zip file into that folder.

**git clone**

```bash
git clone https://github.com/momibun926/redmine_issue_evm [redmine_root]/plugins/redmine_issue_evm
```

(2) Install the gems (from `[redmine_root]`)

```bash
bundle install
```

(3) Run the migration

```bash
bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm RAILS_ENV=production
```

(4) Precompile the assets (the icons and the stylesheet of the plugin)

```bash
bin/rails assets:precompile RAILS_ENV=production
```

(5) Restart Redmine.

If the icons or the layout of the plugin are not shown correctly, clear the cache of your browser (Ctrl+F5).
Run (4) and restart Redmine again whenever you update the plugin and its stylesheets, scripts or images were changed.

# Getting started

(1) Set the permissions in Administration > Roles and permissions. The permissions of this plugin are listed in the section "EVM".

(2) Enable the module "EVM" in Settings > Modules of the project.

(3) Click the "EVM" tab of the project. The first time, the common setting page is shown. Save the setting to start using the plugin.

For recommended setting values and the rules for daily use, see [Getting started with the minimum setup](docs/en/quick-start.md).

# What to know before you use it

The values are calculated from what is entered in the issues. They are right only when the following is kept.

**Issues**

* Only the issues with a start date and a due date (or, when it is empty, the due date of the target version) are counted. The main page shows the number of the issues that are not counted, with a link to them.
* An issue whose estimated time is empty or 0 counts as 0 hours: it adds no EV when it is finished.
* Enter the estimated time on the child issues only, **not on the parent issues**. When both have it, the hours are counted twice.
* The dates of a parent issue come from its children. Keep "Parent tasks attributes" in **Administration > Settings > Issue tracking** of Redmine at "Calculated from subtasks" (the default).
* The EV grows on the day an issue is closed or its done ratio is changed (a done ratio entered when the issue is created counts on that day). Close a finished issue on the same day.
* The AC is the spent time logged on the counted issues only. The spent time logged on the project itself is not in it.

**Projects with descendants**

* The pages of a parent project have all the issues of its descendant projects. Those who are not members of a descendant see the subjects, the assignees and so on of its issues, too.
* So **make everyone who looks at the EVM of the parent project a member of all its descendants**. For the details, see the [feature reference](docs/en/features.md#when-a-project-has-descendants).

**Baselines**

* **As soon as a project has a baseline, the pages always calculate with a baseline** (the latest one, unless you choose another one in the options). The pages have no calculation without it.
* **The issues added after the baseline are in none of the values**: not in BAC, PV, EV and AC, not in the breakdowns, and not in the counts of the delays and overruns. The project can be treated as finished while they are still open.
* When you change a due date or the estimated time, BAC, PV and the judgement of the delays keep the plan of the baseline.
* With a baseline, the plugin assumes that **you make a new baseline as soon as possible after the plan changes**. Until then, BAC and PV do not reflect the added issues, or the changed dates and estimated time.
* So **make a new baseline when you add issues or change the plan**. "Baseline variance" on the main page shows the difference from the plan now.

For the details, see [When you use baselines](docs/en/features.md#when-you-use-baselines).

# Documentation

| If you want to... | Read |
| --- | --- |
| Start with the simplest way to run it | [Getting started with the minimum setup](docs/en/quick-start.md) |
| Understand the EVM values and the charts | [Reading EVM](docs/en/evm-basics.md) |
| Know what to check when a value is bad | [When a value is bad](docs/en/investigate.md) |
| See how the values are calculated, with examples | [How EVM is calculated](docs/en/calculation.md) |
| Use baselines and project reports | [Going further](docs/en/advanced.md) |
| Look up the pages, the permissions and the settings | [Feature reference](docs/en/features.md) |
| Read the values from Excel or other services | [REST API](docs/en/rest-api.md) |
| Solve a problem | [FAQ and troubleshooting](docs/en/faq.md) |
| Upgrade | [Upgrading](docs/en/upgrading.md) / [CHANGELOG](CHANGELOG.md) |

All the pages are listed in the [User Guide](docs/en/index.md).

# Uninstallation

The first command deletes the files attached to the baselines and reports (run it before you remove the folder of the plugin).

```bash
bundle exec rails runner 'Attachment.where(container_type: %w[Evmbaseline ProjectEvmreport]).destroy_all' -e production
bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm VERSION=0 RAILS_ENV=production
```

Then remove the `redmine_issue_evm` folder from `[redmine_root]/plugins/` and restart Redmine.

# Development

## Environment

The plugin is developed and tested with:

* Redmine 7.0.4
* Ruby 4.0.0
* Rails 8.1.4.1
* PostgreSQL

## Contributing

Bug reports, translations and pull requests are welcome. How to run the tests and RuboCop, the
branches, the coding style, the translations and the code reference (YARD) are in
[CONTRIBUTING.md](CONTRIBUTING.md). How the plugin is built (the EVM calculation and the tables) is in
[docs/dev/architecture.md](docs/dev/architecture.md), and how to run and write the tests in
[docs/dev/testing.md](docs/dev/testing.md). To report a security problem, see [SECURITY.md](SECURITY.md).

On every push and pull request to the master and redmine7 branches, GitHub Actions runs RuboCop, the
autoload check and the tests, with PostgreSQL and with MySQL (`.github/workflows/tests.yml`).
Once a week the tests also run against the development version of Redmine. The results are on the "Actions" tab.

# Languages and translators

English, Japanese, Chinese, Czech, Spanish and Portuguese are supported.
I appreciate your cooperation, Wen Wen, Shen.

# License

GNU General Public License v2. See [LICENSE](LICENSE).
