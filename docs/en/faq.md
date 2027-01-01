# FAQ and troubleshooting

[Back to contents](index.md)

## A page does not show

### There is no EVM tab in the project

Check these three things:

1. "EVM" is enabled in the project's **Settings > Modules**
2. Your role has the **View EVM** permission (**Administration > Roles and permissions**)
3. You are a member of the project (this permission works only for members)

### Opening the EVM tab gives "403"

This happens when the project has no common setting yet and you do not have the **Edit Common Setting** permission: the first time, the EVM tab moves you to the page that creates the common setting. Ask someone with the permission to open the EVM tab once and save the common setting.

The common setting cannot be created in a closed project, so a project that was closed without one gives "403" whatever your permissions. Reopen it, save the common setting and close it again.

### The layout is broken, or the tabs show as radio buttons

The plugin's stylesheet is not loaded. Run the following in the Redmine folder and restart Redmine. You also need this after updating the plugin.

```bash
bin/rails assets:precompile RAILS_ENV=production
```

If it still looks wrong, clear the browser cache and reload (Ctrl+F5).

### "No data to display" is shown

No issue is in the calculation. Create issues with a start date and a due date (or a target version that has a date).

## A value looks wrong

### An issue I created is not in the calculation

Look at **Excluded issues**. It lists issues with no start date, or with neither a due date nor a target version that has a date.

If the start date or due date field is disabled for the tracker, you cannot enter it at all. Check the standard fields in **Administration > Trackers**.

### AC is less than the real spent time

AC includes **only the time logged on the issues in the calculation**. These are not included:

- Time logged on the project without choosing an issue
- Time logged on issues left out of the calculation (issues without a start date or due date)

### CPI or ETC is "-"

With no spent time logged (AC is 0), CPI cannot be calculated: it is "-", and so are CR, ETC, EAC and VAC. They are calculated once spent time is logged. While EV is 0, CPI is 0 even with spent time, and ETC, EAC and VAC are "-". SPI is "-" while nothing is planned by the status date (PV is 0).

### I set % Done, but EV did not grow

EV is counted **on the day % Done is changed**. The % Done set when the issue was created is counted **on the day the issue was created**. A change made after the status date you are looking at is not counted. An issue without estimated time adds no EV. On the day an issue is closed, the rest of its estimated time becomes EV. A parent issue whose % Done comes from its subtasks counts nothing on the day it was created.

### BAC is bigger than I expected

Check that you have not entered estimated time on both a parent issue and its children. The plugin calculates each issue on its own, so if the parent also has the total of its children, it is counted twice. We recommend entering estimated time only on child issues (make a child issue for work of the parent itself too). When a parent issue holds estimated time, the main page shows a warning band (**Parent issues hold estimated time**) with a link to the issues.

### Days off and holidays are included in PV

In the **common setting**, check that "Exclude non-working days" is checked and that "Regions to get a holiday" is your region.

The days of the week off follow "Non-working days" in Redmine's **Administration > Settings > Issue tracking** (Saturday and Sunday by default), the same days as the Gantt chart. The public holidays are those of the region in the holidays gem.

Note that when an issue's whole period is on non-working days or holidays, all its days are treated as working days.

### Dates are off by one day

Dates on other pages, such as the project overview and activity, follow the time zone in your account. Without one, the server's time zone (often UTC) is used, so in time zones far from UTC the date can be the previous or next day for part of the day. Set your time zone in **My account**.

The status date on the EVM page is the date on your browser (device) when you first open it.

### The overview page and the EVM page show different values

The summary on the overview page is always calculated for **today** with **the latest baseline**. If you changed the status date on the EVM page, or chose another baseline, the values differ.

### The values changed after I created a baseline

With a baseline, the project's EVM page is calculated with **the latest baseline**. Issues added after the baseline are in none of BAC, PV, EV and AC. When the plan changes (added hours and so on), create a new baseline; writing the reason in its description lets you follow it later. See [Going further](advanced.md#1-baselines-record-the-plan-and-see-changes) for details.

## Running the plugin

### Which features should I use first?

The [minimum setup](quick-start.md) is enough: enter the start date, due date and estimated time on issues, log spent time, and close issues when they are done. Add baselines and project reports when you want to manage plan changes or need regular reports.

### May a parent issue have dates, an assignee, estimated time or % Done?

Leave them empty: a parent issue is a heading for its children. In **Administration > Settings > Issue tracking**, set "Parent tasks attributes" (Start date / Due date, Priority and % Done) to "Calculated from subtasks", and the values of a parent come from its children.

Estimated time entered on a parent is counted in BAC and PV together with that of its children.

- **The total of the children entered on the parent**: the same work is counted twice, and BAC and PV become about twice what was planned. Empty the estimated time of the parent.
- **Hours for work of the parent itself (meetings, putting things together and so on)**: nothing is counted twice, but these hours are hard to earn: with % Done "Calculated from subtasks", they become EV only when the parent is closed. Make a child issue and move them there.

The main page warns of the parent issues that hold estimated time (the band **Parent issues hold estimated time**, with a link to the list); the hours are still counted as they are, so correct them in one of the two ways above. This also happens to an issue that was a single issue and got children later: Redmine then overwrites its dates and (with "Calculated from subtasks") its % Done from the children, so its own hours earn no EV. A % Done entered by hand on a parent is earned too, if the parent has estimated time of its own (a parent whose estimated time is empty adds nothing to PV and EV).

### How big should issues be?

EV is counted on the day an issue is closed (or its % Done is updated). With large issues, EV does not grow until they are finished, so the project looks late. Issues that take one to three days make the chart closer to reality.

### A project report disappeared

When you create a report with the same status date as an existing one, the existing report is replaced. Only one report is kept per status date.

### Are issues of subprojects included?

Yes. The project's EVM includes the issues of all its subprojects. They are counted and listed also for those who are not members of a subproject, so make everyone who looks at the EVM of the parent project a member of all of them (see [When a project has descendants](features.md#when-a-project-has-descendants)).

### I want to calculate with an older baseline

In **Options > Baseline for the EVM values** on the EVM page, choose the baseline and click **Apply**.

### What happens to the EVM data when a project is deleted?

The common setting, baselines and project reports are deleted with it (including those of its subprojects). Archiving a project deletes nothing.

In older versions of the plugin, the EVM data stayed after the project was deleted. To see how many such records are left, run this in the Redmine folder:

```bash
bundle exec rake redmine_issue_evm:orphans:count RAILS_ENV=production
```

To delete them, run the following. This cannot be undone, so back up the database first.

```bash
bundle exec rake redmine_issue_evm:orphans:delete RAILS_ENV=production
```
