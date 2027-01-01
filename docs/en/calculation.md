# How EVM is calculated

How PV, EV and AC are calculated from the issues, with examples. For the meaning of all the values, see [Reading EVM](evm-basics.md).

[Back to contents](index.md)

## The items of an issue

The following items of an issue are used.

* start date
* due date (If empty, the effective date of the version)
* estimated time (If you set it to 0, you will not get PV and EV)
* spent time

If you input these into your project, the plugin calculates both the EVM of each issue and the EVM of the whole project. The PV and EV are calculated for each issue, regardless of the parent-child relationship of the issues. A parent issue is a heading for its children, so enter the estimated time on the child issues only: the main page warns of a parent issue that holds estimated time.

* PV: The estimated time is divided by the number of days (from the start date to the due date, or the effective date of the version) to get the daily workload. The PV is the accumulation of it.
* EV: After an issue is closed, you get the EV on that day. When the done ratio is set, the EV is the estimated time multiplied by the done ratio, on the day when the done ratio is set. The done ratio set when the issue was created counts on the day it was created.
* AC: Total work hours of the issues used for the PV.

**With a baseline**, only the issues of the baseline are counted. The PV comes from the start date, due date and estimated time in the baseline, the EV from the done ratio and the closed date now and the estimated time in the baseline, and the AC is the spent time of the issues of the baseline. The issues added after the baseline are in none of the values. An issue of the baseline is counted in EV and AC even when its start date or due date is empty now. One that has been moved to another project (not a subproject), or deleted, stays in BAC and PV but is not in EV and AC (see [When you use baselines](features.md#when-you-use-baselines)).

## Example

(1) Create an issue with:

* start date: 2015/08/01
* due date: 2015/08/03
* estimated time: 24 hours

At that time, only PV is calculated. As you have not closed the issue yet, EV equals 0.
PV: dividing the estimated time (24 hours) by 3 days (from the start date to the due date) gives 8 hours per day.

| EVM | 8/1 | 8/2 | 8/3 |
| --- | --- | --- | --- |
| PV  | 8   | 16  | 24  |
| EV  | 0   | 0   | 0   |
| AC  | 0   | 0   | 0   |

(2) Input your spent time.

8/1: 10.0 hours, 8/2: 6.0 hours, 8/3: 8.0 hours

| EVM | 8/1 | 8/2 | 8/3 |
| --- | --- | --- | --- |
| PV  | 8   | 16  | 24  |
| EV  | 0   | 0   | 0   |
| AC  | 10  | 16  | 24  |

(3) After finishing the issue, close it on 8/3. EV is calculated on 8/3.

| EVM | 8/1 | 8/2 | 8/3 |
| --- | --- | --- | --- |
| PV  | 8   | 16  | 24  |
| EV  | 0   | 0   | 24  |
| AC  | 10  | 16  | 24  |

Based on these data, the EVM values and the charts are created.

## Reopened issues and the EV on a past status date

The EV on a past status date is calculated from the **recorded changes of % Done** and the **date the issue was last closed**. How the status changed in the past is not looked at, so when a closed issue is reopened, **the EV on a past status date can differ from what you saw before**. The EV of today is not affected.

An issue with 10 hours of estimated time, **closed without setting % Done to 100%**:

| Date | What is done | EV on status date 4/8 | EV on status date 4/15 |
| --- | --- | --- | --- |
| 4/6 | % Done is set to 50% | - | - |
| 4/8 | Closed, % Done left as it is | 10 hours | - |
| 4/10 | Reopened | **5 hours** (what the closing earned is gone) | - |
| 4/15 | Closed again | **5 hours** (the closed date is now 4/15) | 10 hours |

A report made on 4/8 had 10 hours, but the page opened later with the status date 4/8 shows 5 hours.

**Nothing changes when % Done is set to 100% on closing.** The change to 100% on 4/8 stays recorded, so the EV on status date 4/8 is still 10 hours after reopening. If you look back at past values, set % Done to 100% when you close an issue (with "Calculate the issue done ratio with" set to "Use the issue status" in Redmine and 100% given to the closed status, this happens automatically).

The values of a saved **project report** are those of the time it was made, and do not change.

## About working days

1. The non-working days of Redmine and the public holidays (from the holidays gem) can be excluded from the calculation of PV (set it in the common setting page). The non-working days are "Non-working days" in **Administration > Settings > Issue tracking** of Redmine (Saturday and Sunday by default; the examples below use the default).
2. If the period of an issue consists only of non-working days and holidays, all of the days are working days.
3. Holidays are provided by the holidays gem. Set the region in the common setting page (the "Common setting" link at the top right of the main page). The holidays of some regions are known for a range of years only (Japan: 1852 to 2149). A date out of it is counted as a day that is not a holiday.

Example)

In Japan, May 3, May 4 and May 5 are holidays.

* The period includes weekends and holidays

|Start date          |Due date            |Estimated time |Working days|PV per day|
|--------------------|--------------------|---------------|------------|----------|
|May 1, 2017 (Monday)|May 8, 2017 (Monday)|12 hours       |3 days      |4 hours   |

* The period includes weekends and holidays (the due date is a weekend)

|Start date          |Due date            |Estimated time |Working days|PV per day|
|--------------------|--------------------|---------------|------------|----------|
|May 1, 2017 (Monday)|May 7, 2017 (Sunday)|10 hours       |2 days      |5 hours   |

* The period consists only of weekends and holidays

|Start date          |Due date            |Estimated time |Working days|PV per day|
|--------------------|--------------------|---------------|------------|----------|
|May 3, 2017 (Wed)   |May 7, 2017 (Sunday)|20 hours       |5 days      |4 hours   |
