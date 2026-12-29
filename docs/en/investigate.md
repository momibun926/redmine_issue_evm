# When a value is bad: how to look into it

What to check, and in which order, when SV, CV, SPI, CPI or CR says **Slightly behind**, **Behind**, **Over budget** and so on. A bad value can also be hidden while all the cards look good. This page explains how to find it, too.

For the meaning of the values, see [Reading EVM](evm-basics.md).

[Back to contents](index.md)

## 1. First, check that the values are right

A bad value can come from missing input, not from a real delay or overrun. Check this before you look for the cause.

| Check | Where | When it is missing |
| --- | --- | --- |
| Finished issues are closed, or their % Done is updated | **Issues not started or not finished** | EV does not grow, and SV, CV, SPI, CPI and CR are all bad |
| The spent time is logged | AC on the EVM tab | AC is too small, and CV, CPI and CR look **better than they are** |
| The issues have a start date and a due date | **Excluded issues** | The issues are not in the calculation |
| A new baseline was made after the plan changed | The card **Baseline variance** | The values are compared with an old plan (see [When you use baselines](features.md#when-you-use-baselines)) |

## 2. What to look at for each bad value

| Bad value | Meaning | Look at, in this order |
| --- | --- | --- |
| **SV, SPI** | Less is done than planned | 1. Click **Overdue, not finished** and **Past start, not started** below the SV card, and look at the issues<br>2. See in **Versions** and **Assignees** where the delay is<br>3. See TV on the **Earned Schedule** tab: how many days behind |
| **CV, CPI** | The work takes more time than planned | 1. Click **Over estimate, finished** and **Over estimate, not finished** below the CV card, and look at the issues<br>2. See in **Trackers** and **Assignees** which work is over<br>3. Find out from the issues whether the estimate was too small or there was unexpected work |
| **CR** | The schedule and the cost together are bad | CR alone does not tell the cause. Take the worse one of SPI and CPI, and follow its row above |

SV and CV are an **amount** of hours, SPI and CPI are **ratios**. At the start of a project a small difference moves SPI and CPI a lot. In a large project, SV and CV can be tens of hours behind while SPI and CPI are almost 1. When only one of the two is bad, look at the other one as well to see how big the problem is.

**Performance Charts** shows whether it is a short dip or goes on. When the line keeps falling, act early.

## 3. When a bad value is hidden

### CR is good, but SPI or CPI is bad

CR is SPI × CPI, so **a good value of one offsets a bad value of the other, and CR looks good**.

| SPI | CPI | CR | The CR card | What is really going on |
| --- | --- | --- | --- | --- |
| 0.80 | 1.25 | 1.00 | Healthy | 20% behind schedule, with little time spent |
| 1.25 | 0.80 | 1.00 | Healthy | Ahead of schedule, with too much time spent |

**Always look at the SPI and CPI cards, also when CR is "Healthy".** How to read the combinations:

| SPI | CPI | Possible reason | Check |
| --- | --- | --- | --- |
| bad | good | The work starts late, or there are too few people. Or CPI looks good because spent time is not logged | The count of **Past start, not started**, the values in **Assignees**, and whether the spent time is logged |
| good | bad | Overtime or more people keep the pace, or the estimates are too small | **Over estimate, finished** and **Over estimate, not finished**, EAC and VAC (how much over it will be at the end) |
| bad | bad | The estimates or the plan are not realistic | Both of the above. Consider a new plan |

### The totals are good, but some issues are late or over their estimate

SV and CV are totals of all the issues, so the issues that are ahead offset those that are late.

- **The four rows below the SV and CV cards** are counts and hours that nothing offsets. When a row has issues, click its name and look at them, also when the card says "On track" or "Within budget".
- On **the breakdown pages** (Versions, Assignees, Parent issues, Trackers), select all the items and apply: they are compared in one table. A row in the colors of a delay or an overrun has a problem, also when the project as a whole is good.

### SPI looks good near the end of the project

As the work gets done, EV comes close to the total of the plan. SPI then goes toward 1, even when the due date has passed. Near the end, look at **TV** (days behind) and **TPI** on the **Earned Schedule** tab.

### Issues added after the baseline

With a baseline, the issues added after it are in none of the values, nor in the counts of the delays and overruns. Select an item marked "Changed" on the card "Baseline variance", see them under the new issues, and make a new baseline if they belong to the plan.

## 4. The weekly check, step by step

1. Look at the SPI and CPI cards (do not judge by CR alone).
2. See whether the four rows below the SV and CV cards have issues.
3. When a value is bad or a row has issues, narrow it down with the lists of the issues and the breakdown pages.
4. See in **Performance Charts** whether it is better than last week.
5. Write the cause and what you do about it in a [project report](advanced.md#2-project-reports-record-the-status-regularly).
