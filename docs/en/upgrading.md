# Upgrading

What to check when you upgrade the plugin, the newest version first. Read every section that is newer than the version you use now. All the changes are in the [CHANGELOG](../../CHANGELOG.md).

[Back to contents](index.md)

## Steps for every upgrade

1. Replace the files of the plugin with the new version (with git: `git pull` in `[redmine_root]/plugins/redmine_issue_evm`).
2. Run steps (2) to (5) of "Installation" of the [README](../../README.md#installation) again: the gems, the migration, the assets and the restart. A step with nothing to do does no harm.
3. Reload the page with Ctrl+F5 if the icons or the layout look wrong.

## 7.0.8: a security fix, two migrations, and changes of the EVM values

**If you upgrade from 7.0.7, check this.** This version fixes a security problem: upgrade soon.

### What to do

1. Back up the database.
2. **Run the migration** (`bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm RAILS_ENV=production`, see "Installation" of the [README](../../README.md#installation)). Migrations 014 and 015 remove columns that are not used.
3. The stylesheet and the scripts changed: run `bin/rails assets:precompile RAILS_ENV=production` if you use it.
4. Restart Redmine and clear the cache of your browser.

### Going back to 7.0.7

Run `bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm VERSION=13 RAILS_ENV=production` **before** you replace the files of the plugin with 7.0.7. The columns come back, but the saved values of `state`, `view_performance` and `view_issuelist` do not.

### Changes of the EVM values

* A done ratio set when an issue was created is now in EV from the day of the creation.
* The planned start and due date come from the issues with estimated hours only, and stay as they are on days off.
* The forecast finish date is TEAC working days from the planned start date. **It can be much later than before for an overdue project.**
* SPI, CPI, CR, TCPI, SV, CV, ETC, EAC, VAC, ES, TPI and TEAC are calculated from the values before they are rounded. TCPI has two decimals. ETC, EAC and VAC can differ a lot when CPI is small.
* Some values that were 0 are "-" (null in the REST API): TCPI, ES, TV and TPI when BAC is 0, TCPI when EV is over BAC, and TPI before the planned start date.
* The status date ends in the time zone of the user, and must be between 2000-01-01 and 2099-12-31 (the REST API answers 422 out of this range).
* The CSV export has the values of the status date and the baseline shown on the page.

See [CHANGELOG.md](../../CHANGELOG.md) for the details.

## 7.0.7: a migration, the permission of the reports, and changes of the EVM values

**If you upgrade from 7.0.6, check this.**

### What to do

1. **Run the migration** (`bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm RAILS_ENV=production`, see "Installation" of the [README](../../README.md#installation)). Migration 013 records the unit of the values of a project report.
2. The stylesheet and the scripts changed: run `bin/rails assets:precompile RAILS_ENV=production` if you use it.
3. Restart Redmine and clear the cache of your browser.
4. **In Administration > Roles and permissions, give "Edit Project report" to the roles that write reports.** After the upgrade the roles can only view them.
5. If the non-member or anonymous role has "Edit Baseline", "Edit Common Setting" and so on, save that role again (they stay until then).

### Changes of the EVM values

* **Projects with a baseline**: EV and AC count the issues of the baseline only, and EV uses the estimated time of the baseline. The four breakdowns use the baseline too. Issues of the baseline are counted even when their start date or due date has been emptied. The counts and lists of the delays and overruns have the issues of the baseline only. If your plan differs from the baseline, make a new baseline.
* **A value that cannot be calculated is "-"** (null in the REST API) and is not judged: SPI when PV is 0, CPI when AC is 0, CR and so on, TEAC and TVAC when TPI is 0, and TCPI once AC has reached BAC. **Clients of the REST API must accept null.**
* **Forecast finish date**: two errors are fixed, so the date can change in an overdue project whose done ratio was lowered, and in a project with work left and a completion ratio of 100.0%.
* **Project reports**: a new report saves its values in the unit of the common setting ("Unit of the large values", hours by default). Earlier reports are treated as days.

See [CHANGELOG.md](../../CHANGELOG.md) for the details.

## 7.0.6: update issues from the issue lists (no migration)

**If you upgrade from 7.0.5, you only have to restart Redmine.**

* The issue lists of the plugin's pages have check boxes and the context menu of Redmine, so that issues are updated in bulk (see [Screens and features](features.md)). The EVM values are calculated as before.
* No migration is needed.

## 7.0.5: a migration, the default thresholds, and the earned schedule

**If you upgrade from 7.0.4, check this.**

* **Run the migration** (`bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm RAILS_ENV=production`, see "Installation" of the [README](../../README.md#installation)) and restart Redmine. The new migration (012) makes the index on the project of the common setting unique. **It stops without changing anything when a project has two or more settings**: keep one for each project and migrate again (the error message names the projects).
* **The default caution thresholds changed**: SV and CV −8 h (was 0), SPI, CPI and CR 0.95 (was 1.0). A project that leaves the caution fields empty is judged differently. The thresholds of SV and CV must be zero or negative: **a setting with a positive value, or with a late threshold of SV or CV at −8 or above and an empty caution field, gets an error the next time it is saved.**
* The cards of SV and CV show the delays and overruns that their totals can hide, and link to the lists of the issues ("Issues not started or not finished", and the new "Issues over estimate"). An issue due on the status date and not finished, and a parent issue, are no longer in the list of incomplete issues.
* **ES and TV are interpolated** (to 0.1 day), so TPI, TEAC and TVAC change, and the `es` and `tv` of the REST API are decimals. The forecast finish date counts working days when the holidays are left out.
* See [CHANGELOG.md](../../CHANGELOG.md) for the details.

## 7.0.4: the EV of a parent issue changes (no migration)

**If you upgrade from 7.0.3, check this.**

* A parent issue earns nothing of its own any more: the estimated hours of its descendants are earned by the descendants themselves, so counting them for the parent as well counted them twice. This happened in a project where the setting "Parent tasks attributes / % Done" is "independent of subtasks"; with the default, "derived from subtasks", it did not. **In such a project, the EV, SV, CV, SPI, CPI and CR change** (they were too high).
* **A warning for the parent issues that hold estimated time** is new: a band on the main page with the count and the total hours, and a link to the list of the issues. A parent issue is a heading for its children, so it should not hold estimated time (see the [User Guide](quick-start.md)). The calculation is not changed: the hours of a parent are still counted in BAC and PV.
* The charts: the vertical axis of the EVM chart has an upper limit when the daily EAC of the first days would stretch it (a note is shown below the chart), and the performance chart ends on the status date.
* The explanation of the terms is a dialog that **Explanation** at the top right of the main page opens. The option "View explanation of EVM value to sidebar" is gone.
* The pages are faster with many issues (with 1000 issues the main page takes about a third of the time it took). Nothing changes in what they show.
* No migration is needed.

## 7.0.3: a big change of the screens, and a migration

**If you upgrade from 7.0.2 or earlier, check this.**

* **Run the migration** (`bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm RAILS_ENV=production`, see "Installation" of the [README](../../README.md#installation)) and restart Redmine. 7.0.3 has a new migration (011) that adds columns to the common setting (the thresholds, the color scheme and the unit of the large values). Without it, the common setting page and the judgement of the main page do not work. The new columns may be empty (the default values are used), and the migration can be rolled back.
* The main page and the pages to look into the causes of delays are made again. See [CHANGELOG.md](../../CHANGELOG.md) for the details.
* The transitions of the pages changed: **Back** returns to the page you came from, and the five pages to find the causes of delays can be switched at the top right.
* The link "Baseline setting" in the main page is now "Baseline history".

## 7.0.3: the option "Not use" (the baseline) is gone

**If you upgrade from 7.0.2 or earlier, check this.**

The option of the main page to calculate without the baseline ("Not use") is gone.

| | Before 7.0.3 | 7.0.3 and later |
|---|---|---|
| A project with baselines | The option could calculate from the current issues, without the baseline | Always calculated with a baseline (the one chosen, or the latest) |
| A project without baselines | Calculated from the current issues | No change |

* A project that does not use baselines is calculated from the current issues as before, as long as no baseline is created.
* A project that uses baselines: when the plan changes (added hours and so on), create a new baseline (writing the reason in its description lets you follow later why the hours went up or down).
* An old link (a bookmark, for example) with the option "Not use" is calculated with the baseline.
* `baseline=none` of the REST API works as before.

## 7.0.2: working days (non-working days)

**If you upgrade from a version before 7.0.2, check this.**

When "Exclude non-working days" (the non-working days of Redmine and the public holidays from the holidays gem, in the calculation of days) is checked in the common setting, the days of the week that are excluded have changed.

| | Before 7.0.2 | 7.0.2 and later |
|---|---|---|
| Days of the week to exclude | Saturday and Sunday (fixed) | "Non-working days" in **Administration > Settings > Issue tracking** of Redmine |
| Public holidays | Holidays of the region from the holidays gem | No change |

* If the non-working days of Redmine are the default (Saturday and Sunday), the results do not change.
* If the non-working days are not Saturday and Sunday, the working days of the PV change, and so do the values such as PV, SPI and the forecast finish date. The same days of the week are non-working days as in the other pages of Redmine, such as the Gantt chart.
* If all seven days are selected as non-working days, no day of the week is excluded, as in Redmine.
* The PV of the baselines is recalculated in the same way, so the change in the non-working days does not cause a variance from the baseline.
* The values recorded in the reports that were created earlier (PV and SV) do not change. They can differ from the reports that you create after the upgrade by the change in the non-working days.

After the upgrade, check the non-working days of Redmine. If they are not Saturday and Sunday, tell your users about this change.

## 7.0.2: "View EVM" is for the members of the project only

**If you upgrade from a version before 7.0.2, check this.**

The "View EVM" permission has been described as "only the members of the project can use it", but this was not in effect. 7.0.2 fixes it.

| | Before 7.0.2 | 7.0.2 and later |
|---|---|---|
| The "Non member" and "Anonymous" roles | The permission could be given | The permission is not shown in **Administration > Roles and permissions** and cannot be given |
| The roles of the members of the project | The permission can be given | No change |

* If you gave this permission to the "Non member" or "Anonymous" role in an earlier version, the setting stays in the database, and those users can still see the EVM pages until the role is saved again.
* When the role is saved again, the permission is removed. Then the users who are not members of the project, and the users who are not logged in, can no longer see the EVM pages.
* If you showed the EVM of a public project to people who are not its members, add them to the members of the project.

After the upgrade, open the "Non member" and "Anonymous" roles in **Administration > Roles and permissions** and save them again to remove this permission.
