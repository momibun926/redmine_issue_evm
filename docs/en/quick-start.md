# Getting started with the minimum setup

This page describes the simplest way to run the plugin: no baselines and no project reports, **just put the plan in your issues, log spent time, and look at the EVM page**. We recommend starting this way and moving on to [Going further](advanced.md) once you are used to it.

[Back to contents](index.md)

## 1. Preparation (done once by an administrator)

### 1-1. Install the plugin

Follow "Installation" in the [README](../../README.md). If you skip `assets:precompile`, the plugin's pages are not styled correctly.

### 1-2. Give the permissions to roles

In **Administration > Roles and permissions**, give the permissions under "EVM" to the roles that should see EVM (for example, Manager and Developer). The minimum setup needs these two:

| Permission | Give it to |
| --- | --- |
| View EVM | everyone who looks at EVM |
| Edit Common Setting | the person who creates the common setting (for example, the project manager) |

"View EVM" works only for members of the project. When the project has descendants, make those who look at the EVM of the parent project members of all the descendants ([why](features.md#when-a-project-has-descendants)).

### 1-3. Check the Redmine settings

EVM is calculated from standard Redmine fields, so the following must be available:

- In the project's **Settings > Modules**, "Issue tracking" and "Time tracking" are enabled
- For the trackers you use, the standard fields **Start date, Due date and Estimated time** are enabled (check in **Administration > Trackers**)
- In **Administration > Settings > Issue tracking**, under "Parent tasks attributes", set **Start date / Due date, Priority and % Done all to "Calculated from subtasks"** (the Redmine default). The values of a parent issue then come from its children, so nothing has to be entered on the parent

## 2. Enable EVM in the project

1. In the project's **Settings > Modules**, check "EVM" and save.
2. An **EVM** tab appears in the project menu. Click it.
3. The first time, the "Create EVM setting" page opens. For the minimum setup, these values are enough:

| Field | Recommended value | Meaning |
| --- | --- | --- |
| Basis hours of day | `8.0` | Working hours per day, used to convert hours into days |
| Exclude non-working days | checked | PV is spread over working days only (not over the non-working days of Redmine and the public holidays) |
| Regions to get a holiday | your region (for example `us`, `gb`, `jp`) | Where the public holidays come from |
| ETC calculation method | Normal | How the remaining work is estimated. If unsure, choose "Normal" |
| Show forecast line | checked | Shows forecast lines up to completion in the chart |
| SPI / CPI / CR threshold | `0.9` | Values at or below this are judged late (more than 0, up to 0.99) |

4. Save. The EVM page is shown.

## 3. How to enter issues (rules for every member)

The minimum setup has **only three rules**.

1. **When you create an issue, enter the start date, due date and estimated time**
   - Issues without a start date and a due date are left out of the EVM calculation. (If the due date is empty but the target version has a date, the version's date is used.)
   - Issues with no estimated time are included, but count as 0 hours, so they add nothing to PV and EV.
2. **When you work, log the spent time on that issue**
   - AC adds up only the time logged on the issues in the calculation. Time logged on the project without an issue, or on issues left out of the calculation, is not included.
3. **When you finish, set the issue to a closed status**
   - On the day the issue is closed, its whole estimated time is counted as EV.
   - To show progress along the way, update the % Done. On the day you change it, "estimated time × % Done" is counted as EV.

> **Parent and child issues**: a parent issue is a heading for its children. **Do not enter a start date, a due date, an assignee, estimated time or % Done on it**: with the settings of 1-3 above, Redmine fills the dates and the % Done of a parent from its children.
>
> Enter the start date, the due date and the estimated time on the child issues (the issues at the bottom of the tree) only. The plugin calculates PV and EV for each issue, so if the parent also has the hours of its children, they are counted twice. A parent whose estimated time is empty adds nothing to PV and EV. If a parent does hold estimated time (for example, an issue that got children later), the main page warns of it: move the hours to a child issue.

## 4. Reading the page (once a week, just these)

When you open the EVM tab, it shows the values as of today. Look at these first:

| Where | How to read it |
| --- | --- |
| **SPI** and **SV** (cards of "Status against the plan") | Below 1 (SPI) or below 0 (SV) means behind schedule. The card says **Slightly behind** or **Behind** by color, symbol and text |
| **CPI** and **CV** (same cards) | Below 1 (CPI) or below 0 (CV) means the work is taking more time than planned. The card says **Slightly over** or **Over budget** |
| **Project period** (card of "Plan overview") | The planned start and due dates, the days left to the due date, and the number of the issues in the calculation |
| **The four rows below the cards of SV and CV** (Overdue, not finished and so on) | Delays and overruns that the totals offset and hide. Even when the card says on track, a row that stands out needs a look. The name of a row opens the list of its issues |
| **Issues not started or not finished** and **Issues over estimate** (links below the cards of "Status against the plan") | Issues past their due date and not finished or past their start date and not started, and issues over their estimate: the place to start looking for the cause of a delay |

Also check **Excluded issues** (a link below the cards of "Plan overview", with their count) from time to time. Issues with a missing start date or due date show up there.

The large values of the cards are in hours (or days: **Unit of the large values** of the common setting), the other unit below. The table on the **EVM** tab has the upper row in hours and the lower row in days.

## 5. Example

Three people work for one week (Monday, December 7 to Friday, December 11, 2026).

| Issue | Start date | Due date | Estimated time | PV per day |
| --- | --- | --- | --- | --- |
| A Design | 12/7 | 12/8 | 16 hours | 8 hours |
| B Implementation | 12/9 | 12/11 | 24 hours | 8 hours |
| C Test preparation | 12/7 | 12/11 | 10 hours | 2 hours |

BAC (total estimated time) is 50 hours.

At the end of December 9, the state is:

- A was closed on 12/8. Spent time: 10 hours on 12/7 and 8 hours on 12/8
- C's % Done was updated to 50% on 12/9. Spent time: 2 hours each day from 12/7 to 12/9
- B was started on 12/9 with 4 hours of work. % Done is still 0%

With the status date 12/9, the values are:

| Value | Calculation | Result |
| --- | --- | --- |
| PV | A 16 + B 8 + C 6 | 30 hours |
| EV | A 16 + C 10 × 50% | 21 hours |
| AC | A 18 + B 4 + C 6 | 28 hours |
| SV | EV − PV | −9 hours (behind) |
| CV | EV − AC | −7 hours (over) |
| SPI | EV ÷ PV | 0.70 |
| CPI | EV ÷ AC | 0.75 |
| ETC (Normal) | (BAC − EV) ÷ CPI | about 38.7 hours |
| EAC | AC + ETC | about 66.7 hours |

Both SPI and CPI are at or below the 0.9 threshold, so the SPI card says **Behind** and the CPI card **Over budget**. Read it as: "We are behind schedule and the work is also taking more time than planned. At this rate the whole project will take about 67 hours."

## What to read next

- When a value is bad: [When a value is bad: how to look into it](investigate.md)
- More about the values: [Reading EVM](evm-basics.md)
- Recording plan changes, or reporting regularly: [Going further](advanced.md) (before you make a baseline, read [When you use baselines](features.md#when-you-use-baselines))
- When a value looks wrong: [FAQ and troubleshooting](faq.md)
