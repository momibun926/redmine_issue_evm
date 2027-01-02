# Going further

Once you are used to the [minimum setup](quick-start.md), add the following features as you need them. Each one can be used on its own, so there is no need to start them all at once.

[Back to contents](index.md)

| Feature | Use it when you want to |
| --- | --- |
| [Baselines](#1-baselines-record-the-plan-and-see-changes) | Record plan changes (added issues, later due dates) and compare them |
| [Project reports](#2-project-reports-record-the-status-regularly) | Keep the EVM values and your comments weekly or monthly |
| [Breakdown pages](#3-breakdown-pages-narrow-down-the-cause) | Find which version, assignee or work a delay or overrun comes from |
| [Status date and CSV](#4-status-date-and-csv-export) | See the values at a past date, or work with them in a spreadsheet |
| [REST API](#7-rest-api-use-the-evm-values-from-excel-and-other-services) | Use the EVM values from Excel or other services |

## 1. Baselines (record the plan and see changes)

### What a baseline is

A baseline is **a copy of the start date, due date and estimated time of each issue at the moment it is created**. With a baseline, you can compare with "the original plan" even after issues are added or due dates move.

### Permissions

| Permission | What it allows |
| --- | --- |
| View Baseline | View the list (history) and details of baselines |
| Edit Baseline | Create, edit and delete baselines |

### How to create one

1. Click **New baseline** below the plan overview of the EVM page (**Baseline history** there opens the list of the baselines).
2. On the page to create it, BAC, start date and due date show values calculated from the current issues (they cannot be changed). Start date and due date are the period of the plan of the EVM: of the issues with estimated hours (of all of them when none has), with the due date of the version for an issue without a due date. The list and the page of a baseline show the same.
3. Enter the subject, the status date of the baseline and a description, then create it.

The status date of the baseline is a date for your records (for example, the day the plan was approved). It is not used in the EVM calculation.

### When to create one

- Create one **when the plan is fixed** (after the kickoff or plan approval).
- Create a new one **when the plan changes** (added hours, added scope, a new release date). Writing the reason of the change in the description lets you follow later why the hours went up or down.
- Putting a date or reason in the subject makes them easy to tell apart in the history (for example, `2026-12-01 initial plan`, `2027-01-15 after adding feature X`).

When you create a new baseline, it becomes "Latest" and the earlier ones become "old". If you delete the latest baseline, the newest remaining one becomes "Latest" again.

### What changes when there is a baseline

- **The project's EVM page is calculated with the latest baseline**. BAC and PV are the plan of the baseline; EV and AC are the progress and the spent time of the issues of the baseline (EV with the estimated time of the baseline). The issues added after the baseline are in none of the values. In other words, it shows how far you are against the original plan.
- **Baseline variance** appears in the plan overview, showing whether BAC, the due date of the project or the schedule has changed. An item marked "Changed" opens the lists of new, modified and removed issues.
- A line for the baseline's PV is added to the EVM chart.

A project that has baselines is always calculated with a baseline (there is no calculation without one). To calculate with the current plan, create a new baseline. You can also choose an older baseline in **Options > Baseline for the EVM values**.

> A project that does not use baselines is always calculated from the current issues, as long as no baseline is created.
>
> The breakdown pages (versions, assignees, parent issues and trackers) are calculated with the same baseline (see [Features](features.md)).

## 2. Project reports (record the status regularly)

### What a project report is

A project report records the EVM values at that time (BAC, PV, EV, AC, SV and CV) together with your written comments. The difference from the previous report is also shown, which helps in a weekly meeting to explain "what changed since last week".

| Permission | What it allows |
| --- | --- |
| View Project report | See the report list and the reports |
| Edit Project report | Create, edit and delete reports |

### How to use it

1. On the project's EVM page, show the status date you want to report (usually today).
2. Click **Project report** at the top right.
3. "Previously reported EVM", "EVM on status date" and "Previously reported EVM differences" are shown. The report details are filled in with the text of the previous report, so edit it and save. When you create the report of a status date again, they start with the text of that report.
4. Past reports are in **Report list**.

### Things to know

- The values in a report are in the **Unit of the large values** of the common setting (hours or days) at the time the report is created. Days are the hours divided by "Basis hours of day". The unit is recorded with the report, and shown in the report list and on the pages of the report.
- When you change the "Unit of the large values" later, the values and the unit of the earlier reports stay as they are. When the previous report is in another unit, "Previously reported EVM differences" converts its values to the unit of the report on the page, with the current "Basis hours of day" of the common setting. Values in days have one decimal place, so a converted difference can be slightly off.
- The values of the reports created with 7.0.6 or earlier are in **days**, whatever the setting is.
- The report also records the baseline used on the page.
- **If you create a report with the same status date as an existing one, the existing one is replaced** (one report per status date).
- The report text can have pasted images ([Attached files and images](features.md#attached-files-and-images)).
- Reports and baselines also appear in Redmine's **Activity** and **Search**.

### A suggested format

If you use the same headings every time, you only need to edit the previous text.

```text
h3. Status
SPI 0.85, CPI 0.92. Implementation is still behind.

h3. Cause
Two days lost waiting for the review of feature X.

h3. Action
One more reviewer added. Aim for SPI 0.95 by 12/20.
```

## 3. Breakdown pages (narrow down the cause)

The values for the whole project do not tell you where the delay is. The links of "Find the causes of delays" on the EVM page open breakdowns.

| Page | Good for |
| --- | --- |
| Versions | Comparing the progress of each release |
| Assignees | Seeing each member's progress and workload. With the chart shown, the estimated working hours per day and a line for "Basis hours of day" tell you where too much is planned |
| Parent issues | Looking at each group, when features or phases are grouped under parent issues |
| Trackers | Looking at each kind of work, such as Feature or Bug. You can also leave out trackers you do not want to include |

They all work the same way: choose items from the list in **Options** (you can choose several) and click **Apply**. A table of the EVM values has a row for each chosen item (in the **Unit of the large values** of the common setting, in the colors of the judgement of the cards). For example, choose all the assignees to see who is behind in one table. To see the chart of each item too, turn on **Show the EVM chart** in the options.

## 4. Status date and CSV export

- **Status date**: set "Status date" in Options to a past date to see the values as of that day. Useful for retrospectives or for writing a report afterwards. **Clear** returns to today.
- **Explanation**: click **Explanation** at the top right of the main page to open what each value means in a dialog. It has a box for each group (the value on the status date, the variance, the performance and the forecast), in two columns on a wide screen. Esc, **Close** or a click outside the box closes it. Handy when looking at the page with members who are new to EVM.
- **CSV**: the **CSV** link at the bottom of the main page exports the cumulative PV, EV and AC for each date. The values are hours with two decimals (the cards of the page show one decimal, so the last digit can look different).

## 5. The project overview page

For projects with a common setting, the project's **Overview** page shows an EVM summary as of today (BAC, PV, EV, AC, SV, CV, SPI and CPI). If there is a baseline, the latest one is used. You can check the state of the project without opening the EVM page.

## 6. Reviewing the common setting

You can change the common setting at any time from **Common setting** at the top right of the EVM page (permission: Edit Common Setting).

| Field | When to review it |
| --- | --- |
| Basis hours of day | When the real working hours per day are far from 8 (this changes the values in days and the line on the assignee chart) |
| Holidays and region | When the project follows the holidays of another region |
| ETC calculation method | When the forecast seems too optimistic or too pessimistic (see [Reading EVM](evm-basics.md#3-forecasts)) |
| Thresholds | When too many or too few values are judged late or caution |
| Color scheme | When the colors of the judgement are hard to tell apart (for color vision deficiency, monochrome) |
| Unit of the large values | When you want the cards and the breakdown tables in days, not hours (the unit of the new project reports changes, too: see [Things to know](#things-to-know)) |

## 7. REST API (use the EVM values from Excel and other services)

The values of the table on the EVM tab (BAC, PV, EV, AC, SV, CV, SPI, CPI, CR, ETC, EAC, VAC, TCPI, and the ES values) can be read as JSON or XML. You can load them into Excel to make your own summary, list the values of several projects, or post them to a chat tool every week. For the full list of parameters and fields, see the [REST API reference](rest-api.md).

### Preparation

1. An administrator turns on "Enable REST web service" in **Administration > Settings > API**.
2. The calling user must be a member of the project with the "View EVM" permission.
3. Find the **API access key** on the right of that user's **My account** page (click "Show").

When another service calls the API regularly, create a user just for it and make it a member of only the projects it needs, so that it sees no more than that.

### How to call it

```text
https://<Redmine address>/projects/<project identifier>/evms.json
```

| Parameter | Value | Meaning |
| --- | --- | --- |
| `baseline` | `latest` (default) | Calculate with the latest baseline; without one when the project has no baseline. |
| | `none` | Calculate without a baseline, with the current state of the issues. |
| `basis_date` | like `2026-11-27` | Status date. Today when it is not given. |

Pass the API access key in the `X-Redmine-API-Key` header. The `baseline` of the response tells which calculation was used (the baseline, or none). `hours` is in hours and `days` in days (divided by "Basis hours of day" of the common setting): the same values as the upper and lower rows of the table on the EVM tab.

### From Excel (Power Query)

With Power Query in Excel (Microsoft 365, or Excel 2016 or later for Windows), **Refresh** brings the latest values at any time.

1. Choose **Data > Get Data > From Other Sources > Blank Query**.
2. In the Power Query Editor, open **Home > Advanced Editor** and replace the text with the following. Change `url`, `project` and `apiKey` for your environment.

```text
let
    url = "https://redmine.example.com",
    project = "myproject",
    apiKey = "<API access key>",
    source = Json.Document(Web.Contents(url, [
        RelativePath = "projects/" & project & "/evms.json",
        Query = [baseline = "latest"],
        Headers = [#"X-Redmine-API-Key" = apiKey]
    ])),
    evm = source[evm],
    table = Table.FromColumns(
        {Record.FieldNames(evm[hours]), Record.FieldValues(evm[hours]), Record.FieldValues(evm[days])},
        {"Indicator", "Hours", "Days"})
in
    table
```

3. If "Please specify how to connect" appears, click **Edit Credentials**, choose **Anonymous** and click **Connect** (the key is sent in the header).
4. **Home > Close & Load** puts a table of "Indicator, Hours, Days" on the sheet. To get new values, use **Data > Refresh All**.

- For the values without a baseline, change `baseline = "latest"` to `baseline = "none"`. For the values of a past day, add the status date: `Query = [baseline = "latest", basis_date = "2026-11-01"]`.
- When the project is finished, ETC, EAC, VAC and TCPI are empty (shown as "-" on the EVM tab). So are the values that cannot be calculated, such as CPI without spent time.
- **Caution**: the API access key is saved in the workbook. Do not give a workbook with your key to others; when you share a workbook, have each person put in their own key. If a key leaks, reset it on the My account page and the old key stops working.

### From other services and scripts

curl is handy to try it from the command line:

```bash
curl -H "X-Redmine-API-Key: <API access key>" "https://redmine.example.com/projects/myproject/evms.json?baseline=none"
```

An example in Python (prints SPI and CPI):

```python
import requests

res = requests.get(
    "https://redmine.example.com/projects/myproject/evms.json",
    params={"baseline": "latest"},
    headers={"X-Redmine-API-Key": "<API access key>"},
    timeout=30,
)
res.raise_for_status()
evm = res.json()["evm"]
print(evm["basis_date"], "SPI", evm["hours"]["spi"], "CPI", evm["hours"]["cpi"])
```

Ideas:

- **Regular records and notices**: call it on a fixed day every week and append SPI and CPI to a spreadsheet, or post them to a chat. Unlike [project reports](#2-project-reports-record-the-status-regularly), nobody has to open Redmine.
- **A list of several projects**: call it for each project identifier and put the SPI and CPI of every project in one table.
- **Alerts on thresholds**: send a notice from outside when SPI or CPI falls below the thresholds of the common setting.

### When it does not work

| What you see | Cause and what to do |
| --- | --- |
| 403 Forbidden | The REST API is off, the user is not a member of the project or lacks the permission, or the EVM module is not enabled in the project |
| 401 Unauthorized | The API access key is wrong or not sent |
| 404 Not Found | The project identifier is wrong |
| 422 with `errors` | `baseline` is not `latest` or `none`, `basis_date` is not a date, or the project has no common setting (see the message) |
| `no_data` is `true` | No issues to calculate (issues need a start date, a due date and estimated time) |
