# Reading EVM

EVM (Earned Value Management) compares three values — the plan, the work done and the actual cost — to show delays and cost overruns as numbers. This page explains what the values on the plugin's pages mean and how to read them.

[Back to contents](index.md)

## 1. The three basic values

In this plugin the unit is hours. (The lower row of the tables is in days: hours divided by "Basis hours of day" in the common setting.)

| Value | Name | How the plugin calculates it |
| --- | --- | --- |
| **PV** | Planned Value | The estimated time of each issue, spread evenly over the working days from its start date to its due date, added up to the status date |
| **EV** | Earned Value | The estimated time of the closed issues. When % Done is set, "estimated time × % Done" is counted on the day % Done was changed (the % Done set at the creation, on the day the issue was created) |
| **AC** | Actual Cost | The total spent time logged on the issues in the calculation |

In short: PV is "how much should be done by now", EV is "how much is actually done", and AC is "how much time it actually took".

What the calculation is based on:

- **Issues in the calculation**: the issues of the project and its subprojects that have a start date and a due date (or, without a due date, a version that has one). The other issues are listed on **Excluded issues**, linked from the main page.
- **Start and due date of the plan**: the earliest start date and the latest due date of the issues with estimated time above 0 (the date itself, also when it is a non-working day). Issues with 0 or no estimated time do not widen the plan. When no issue has estimated time, the dates of all issues are used. The same applies to a baseline.
- **Working days**: when "Exclude non-working days" is on in the common setting, the non-working days of Redmine (**Administration > Settings > Issue tracking**, "Non-working days") and the public holidays of the region of "Regions to get a holiday" are left out. When it is off, every day is a working day. An issue whose whole period is non-working days counts all of its days. The spreading of PV, SAC, AT, ES and the forecast finish date are counted in these working days.
- **Parent issues**: the estimated time of a parent issue itself is counted in BAC and PV like any issue. It earns EV by the % done of the parent itself (and by closing it), like any issue. It earns nothing for the hours of its children, because they earn their own (so nothing is counted twice). Put estimated time on the child issues only (see the [FAQ](faq.md)).

## 2. Variances and performance

| Value | Calculation | How to read it |
| --- | --- | --- |
| **BAC** | Total estimated time of all issues | The planned size of the whole project |
| **% Complete** (Complete EV) | EV ÷ BAC (from the values before rounding to 0.1) | What percentage of the whole is done |
| **SV** | EV − PV | Negative means behind schedule |
| **CV** | EV − AC | Negative means over cost (more spent time than planned) |
| **SPI** | EV ÷ PV | Below 1 means behind. 0.8 means "at 80% of the planned pace" |
| **CPI** | EV ÷ AC | Below 1 means over. 0.8 means "one hour of work produces only 0.8 hours of progress" |
| **CR** | SPI × CPI | Combined schedule and cost performance. 1 or more is good, but a good SPI or CPI can hide a bad value of the other |

SV, CV, SPI, CPI and CR are judged by the thresholds of the common setting and shown by color, symbol and text on the cards and in the cells of the tables. At or below the late threshold they are **Behind** (CV and CPI: **Over budget**, CR: **At risk**); above it but below the caution threshold (`0.95` for SPI, CPI and CR, `-8` hours for SV and CV, unless you change them) they are **Slightly behind** (**Slightly over**, **Watch**). Nothing is judged before anything is planned by the status date (PV 0). A value that cannot be calculated is shown as "-" and is not judged (SPI when PV is 0, CPI when AC is 0, CR in either case).

What to check when a value is bad, and how to find a problem behind good values, is in [When a value is bad](investigate.md).

## 3. Forecasts

| Value | Calculation | How to read it |
| --- | --- | --- |
| **ETC** | Estimate of the remaining work (see the table below) | How many more hours it will take |
| **EAC** | AC + ETC | How many hours it will take in total |
| **VAC** | BAC − EAC | Negative means the project is expected to finish over the plan |
| **TCPI** | (BAC − EV) ÷ (BAC − AC) | The performance needed to finish within the remaining estimate. Above 1 means you must work more efficiently than now to stay within the plan. "-" once AC has reached BAC, as no budget is left, when BAC is 0 and when EV is over BAC |

SPI, CPI, CR and TCPI are calculated from PV, EV and AC before they are rounded to 0.1. They are therefore the same in hours and in days, and can differ by about 0.01 from the division of the PV and EV shown.

SV, CV, ETC, EAC and VAC are also calculated from the values before they are rounded (ETC from CPI and CR before they are rounded), and rounded to 0.1 at the end. They can therefore differ by about 0.1 from the calculation with the values shown (such as EV − PV). When CPI is small, ETC differs more from the division by the CPI shown with two decimals.

The ETC method is chosen from three options in the common setting.

| Option | Calculation | Assumption |
| --- | --- | --- |
| Optimistic | BAC − EV | The rest goes as planned |
| Normal | (BAC − EV) ÷ CPI | The rest goes at the same cost performance as so far |
| Pessimistic | (BAC − EV) ÷ CR | The rest goes at the same cost and schedule performance as so far |

When the project is finished, the forecast values are shown as "-".

## 4. ES (Earned Schedule)

SV and SPI are in units of time (effort), so they do not tell you "how many days behind" you are, and near the end of a project SPI tends toward 1 even when the project is late. ES shows the schedule in days instead. It is on the **Earned Schedule** tab next to the EVM tab (the unit is days).

| Value | Meaning |
| --- | --- |
| **SAC** | Planned duration (working days from the start date to the end date) |
| **ES** | The day in the plan on which the current EV should have been reached |
| **AT** | Working days from the start date to the status date (or to the finish date, if finished) |
| **TV** | ES − AT. Negative means behind by that many days |
| **TPI** | ES ÷ AT. Below 1 means behind. ES is divided before it is rounded, so it can differ from the division of the ES shown. "-" when the status date is before the planned start date, or the project was finished before it: AT is 0, so it cannot be calculated |
| **TEAC** | SAC ÷ TPI. Total duration if the current pace continues. It is divided by ES ÷ AT before they are rounded, so it can differ from the division by the TPI shown. "-" when TPI is 0 (such as when EV is 0), as it cannot be calculated |
| **TVAC** | SAC − TEAC. Negative means the project is expected to finish that many days late. "-" when TEAC is "-" |

ES is the working days before the day on which the cumulative PV goes above the current EV, plus the part of that day that EV has reached (the standard way; when that day is day C+1, ES = C + (EV − PV<sub>C</sub>) ÷ (PV<sub>C+1</sub> − PV<sub>C</sub>)). ES and TV are given to 0.1 day. When BAC is 0 (no issue of the target has estimated hours), there is no plan to measure against: ES, TV, TPI, TEAC and TVAC are "-". Such a plan is not finished by its EV reaching BAC either (it is finished when all its issues are closed).

## 5. Reading the charts

### EVM Charts

Shows the cumulative PV, EV and AC by date.

- If the **EV line is below the PV line**, you are behind schedule. If the **AC line is above the EV line**, you are over cost.
- The horizontal axis starts at the start date of the plan or at the first progress (spent time, a change of the done ratio, a closed issue), whichever is earlier, or at the status date when that is before both. When only the EV of the creation date of issues created with a done ratio is before that, the axis is not stretched: it is shown in the EV of the first date (the CSV does the same).
- When a baseline is used, the baseline's PV is also shown. The gap to the current PV is the change in the plan (added issues, changed due dates).
- When "Show forecast line" is enabled in the common setting, forecast lines up to completion are shown too. EAC is a line of long dashes, and the AC forecast one of short dashes. The forecast lines end on the **forecast finish date**: the TEAC-th working day counted from the start date of the plan (TEAC = SAC ÷ TPI, the value of the ES table), or the status date when that would be earlier. While EV is still 0, and when the status date is before the start date of the plan (there is no pace yet), it is the due date (when EV is 0 and the due date is past, there is no forecast finish date and the forecast lines of AC and EV are not drawn); when everything is done, the finished date (the day EV reached BAC). When there is EV but no TEAC (TPI is 0.00), there is no pace to forecast from: there is no forecast finish date and the forecast lines of AC and EV are not drawn.
- The daily EAC (the faint dashed line) is hidden at first. A click on "Daily EAC" in the legend shows it, and another click hides it. It is AC + (BAC − EV) ÷ CPI of each day on which EV or AC changed, calculated from the values before they are rounded (whatever the ETC method of the setting). It has no value on the days on which EV or AC is 0, because it cannot be calculated. It is extremely large on the first days, when EV and AC are still small. So that it does not squeeze the other lines while it is shown, the vertical axis stops at 1.5 times the largest of the other values, and the part above it is cut at the top, with a note below the chart.

### Performance Charts

Shows SPI, CPI and CR over time, up to the status date. On the days with no EV earned or no spent time logged, EV and AC are filled in on a straight line between the values around them (PV is filled in the same way on the days that have none, such as non-working days). So the chart on such a day can differ from what the pages show with that day as the status date. The more often members close issues and log spent time, the shorter the filled periods are and the closer the chart is to what really happened.

## 6. Common misreadings

- **Without logged spent time, CPI is not calculated** (when AC is 0, CPI and CR are shown as "-"). When CPI is "-" or 0, ETC, EAC and VAC are "-" with every calculation method, and the chart has no line of EAC and of the AC forecast.
- **EV hardly grows until issues are closed.** If you do not use % Done, EV jumps on the day a large issue is closed. Splitting issues into pieces of one to three days makes the chart closer to reality.
- **Issues without estimated time add nothing to PV or EV.** If only spent time is logged on them, only AC grows and CPI goes down.
