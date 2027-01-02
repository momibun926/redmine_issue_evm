# Feature reference

What each page shows and which permission it needs. For the meaning of the values, see [Reading EVM](evm-basics.md).

[Back to contents](index.md)

## Permissions

Set them under "EVM" in **Administration > Roles and permissions**.

| Permission | Pages and actions |
| --- | --- |
| View EVM | The EVM tab and its pages (Project, Versions, Assignees, Parent issues, Trackers, Issues not started or not finished, Issues over estimate, Excluded issues, baseline variance details). Members of the project only |
| View Baseline | Baseline list (history) and details |
| Edit Baseline | Create, edit and delete baselines (viewing included). Members of the project only |
| Edit Common Setting | Create and edit the common setting. Members of the project only |
| View Project report | Project report list and details |
| Edit Project report | Create, edit and delete project reports (viewing included). Members of the project only |

**View Baseline** and **View Project report**, which are not limited to the members, can be given to the roles "Non member" and "Anonymous" too. Then, in a public project, those who are not members (with "Anonymous", also those who are not logged in) can read the baselines (name, description, BAC, period and so on) and the values and texts of the project reports. Do not give them to these roles if you do not want that.

### Closed projects

In a closed project, those who have a permission to view (View EVM, View Baseline, View Project report) can still see the EVM pages, the baselines, the project reports and the EVM box of the overview page. The CSV export, the REST API, the activity page and the search work too. Nothing can be created, edited or deleted, and the common setting cannot be changed (as with the issues of Redmine).

A project that was closed without a saved common setting cannot open the EVM pages. Reopen it, save the common setting and close it again.

### When a project has descendants

The EVM pages are made for **looking at all the issues of the descendant projects together, from the parent project**. The issues of the descendants are counted and listed whether or not the person who looks at the page is a member of those projects.

- **Make everyone who looks at the EVM of the parent project a member of all its descendants.** Those who are not still see the issues of the descendants: the subject, the assignee, the estimated time, the spent time and so on.
- When a descendant must not be seen by someone, do not give their role "View EVM" in the parent project, or do not make that project a descendant.
- For the same reason, private issues are counted and listed too. The total of the spent time (AC) is that of everyone, whatever the permissions of the person who looks at it.

## Moving between pages

The list of the pages and a diagram of how they link are in [Pages and navigation](screens.md).

On the Project page (the main page), the top right has **Explanation**, **Project report** (a button), **Report list** and **Common setting**. **Explanation** opens what each value means in a dialog. The other pages are linked from inside the page:

- A warning band (**Parent issues hold estimated time**, with the count and the total hours) appears below the plan overview when a parent issue holds estimated time. **Show the issues** opens a list of them. The hours are counted as they are; the band is there to move them to the children
- Inside the card **Baseline variance** of the plan overview: the items marked "Changed" (to the variance from the baseline) and **New baseline**
- The row below the plan overview (**Review the plan**): **Excluded issues** (with their count) and **Baseline history**
- The rows of the cards of SV and CV: the lists of **Issues not started or not finished** and **Issues over estimate**
- The row below the status against the plan (**Find the causes of delays**): **Versions**, **Assignees**, **Parent issues** and **Trackers** (with the count of their items)
- The names of the four rows below the cards of SV and CV (**Overdue, not finished** and so on) link to their lists too

The six pages to find the causes of delays (**Issues not started or not finished**, **Issues over estimate**, **Versions**, **Assignees**, **Parent issues** and **Trackers**) can be switched at the top right without going back to the main page (the current one is in bold). **Main** at the top right always goes back to the main page (the page of the excluded issues does not have it).

**Back** returns to the page from which you opened the page, and its name tells where it goes (for example "Back to Main"). If you change the status date on one of these pages, the main page you return to keeps its own status date. When you save a baseline or a report, you move to its list, with a message and the saved row highlighted. **Back** on the list goes to the main page.

Each link is shown only when you have its permission.

## Options (all pages)

Open **Options** at the top of the page to change what is shown, then click **Apply**. **Clear** returns to today's date.

| Option | Page | What it does |
| --- | --- | --- |
| Status date | all | The date the values are calculated for. When you first open the page, it is today's date on your browser (device). It can be from 2000-01-01 to 2099-12-31 (a date out of this range is taken as today) |
| Baseline for the EVM values | Project, the four breakdown pages | Shown only when there are baselines. The latest baseline unless you choose another. A project that has baselines is always calculated with one of them |
| Selection | the four breakdown pages | Choose versions, assignees, parent issues or trackers (several can be chosen) |
| Show the EVM chart | the four breakdown pages | Shows a table and the EVM chart for each chosen item. Off at first (one table, to compare the items) |

## Project (main page)

EVM for the whole project, including subprojects.

The **status date** and the **baseline** of the values ("None" when no baseline is used) are always shown on the right of the title of the page. A long name of a baseline is cut; hold the mouse over it to see all of it. The four breakdown pages and the pages that list issues show them in the same place (the pages of the excluded issues and of the parent issues with estimated time show the status date only).

The page has three parts; the **?** mark next to the heading of each part opens its explanation; Esc, **×** or a click outside closes it. The colors of the judgement follow the **Color scheme** of the common setting, and the large values are in its **Unit of the large values** (the other unit below).

**Plan overview**

| Item | Content |
| --- | --- |
| Project period (the first card) | Planned start date to due date, the days left to the due date, and the target issues (in the calculation / all). When the project is finished, the finished date is at the vertical line of the chart |
| BAC / PV / EV / AC | Cards of the values as of the status date. The EV card also shows the completion rate |
| Baseline variance | Changed / Not changed for BAC, the due date of the project and the schedule, against the baseline in use. A change of BAC shows its amount (for example `+40 h (+5 days)`), a change of the due date the days it moved (working days when the non-working days are excluded) and the dates. It is a card like that of the project period, in the full width. When any of them has changed, its top line has the color of "late" and a warning icon is before its name (see "When you use baselines" below). Without a baseline: "There is no baseline" (to those who have a permission of the baselines). An item marked "Changed" is a link to the variance details (with the look of the rows of the cards of SV and CV). At the bottom of the card: **New baseline** (with its permission) |
| Review the plan (the row of links) | **Excluded issues** (with their count) and **Baseline history** (with its permission) |

**Status against the plan**

| Item | Content |
| --- | --- |
| SV / CV / SPI / CPI / CR | Cards with the judgement of the thresholds of the common setting, told by color, symbol and text. The text is in the words of each indicator: SV and SPI (schedule) **On track**, **Slightly behind** or **Behind**; CV and CPI (cost) **Within budget**, **Slightly over** or **Over budget**; CR (both) **Healthy**, **Watch** or **At risk**. Nothing is judged before anything is planned by the status date (PV 0). SV and CV are in hours (or days), SPI, CPI and CR show their threshold of late |
| Hidden delays and overruns (the four rows below the cards of SV and CV) | SV and CV are sums over the issues, so an issue that is late can be offset by one that is ahead, and the total looks good. The rows count those issues on their own, without offsetting them: their number and total (in the unit of the display). The card of SV has **Overdue, not finished** (due before the status date and not finished: their estimated time) and **Past start, not started** (past the start date, but the status on the status date is still the default status of the tracker); the card of CV has **Over estimate, finished** and **Over estimate, not finished** (the spent time until the status date over the estimate). A row stands out only when the card is judged good although it has such issues. Finished means closed by the status date, or 100% done on the status date (an issue created after the status date counts as 0% done and in the default status of its tracker). Parent issues are not counted. With a baseline, only its issues are counted (as in SV and CV), and its start dates, due dates and estimated time judge them. The name of a row opens the list of its issues |
| Find the causes of delays | Links to the four breakdown pages (with the count of their items). The lists of the issues not started or not finished and over estimate open from the rows of the cards of SV and CV |

**Trend and forecast**: four tabs (the forecasts assume that the current pace goes on). The keyboard reaches them (Tab, then the arrow keys).

**Tabs**

| Tab | Content |
| --- | --- |
| EVM Charts | Cumulative PV, EV and AC. The baseline's PV and forecast lines (when enabled). The legend is in the language of the user. The PV, EV and AC lines are told apart by the shape of their points too (circle, triangle, square; the same for SPI, CPI and CR). The charts are not animated when the system or the browser is set to reduce motion. The daily EAC is hidden at first; a click on the legend shows it. When it becomes extremely large at the start and squeezes the other lines, the part above the upper limit of the axis (1.5 times the largest of BAC, EAC, ...) is cut, with a note below the chart |
| Performance Charts | SPI, CPI and CR over time, up to the status date (the finished date, if finished) |
| Elements of Earned Value Management | BAC, % Complete, PV, EV, AC, SV, CV, SPI, CPI, CR, EAC, ETC, VAC, TCPI in one table: the upper row in hours, the lower row in days, so that it can be copied into a spreadsheet as it is. The cells of SV, CV, SPI, CPI and CR are in the colors of the judgement of the cards (both rows judged by the values in hours). |
| Earned Schedule | SAC, ES, AT, TV, TPI, TEAC, TVAC (in days) in one table. ES is the working days before the day on which the PV goes above EV, and the part of that day that EV has earned (the standard way). ES and TV are to 0.1 day |

![Main page](../../images/screenshot_main1.png)

**Print (save as a PDF)**: printed from the browser, the main page is two pages of A4 landscape. The first page has the cards of "Plan overview" and "Status against the plan" (with the title, the status date, the baseline and the warnings), the second the EVM chart of "Trend and forecast", whichever tab is selected. The links, the options and the buttons are not printed. The orientation and the background colors need no setting in the print dialog.

The dialog that **Explanation** at the top right opens.

![Explanation](../../images/screenshot_explanation.png)

## Versions / Assignees / Parent issues / Trackers

Shows the EVM values (BAC, % Complete, PV, EV, AC, SV, CV, SPI, CPI, CR) of the chosen items in one table, a row for each item, so that the items can be compared. The values are in the **Unit of the large values** of the common setting (hours or days; the unit is written below the table), and the table can be copied into a spreadsheet as it is. The cells of SV, CV, SPI, CPI and CR are in the colors of the judgement of the cards of the main page (SV and CV judged in hours; no color for an item with PV 0), and SPI, CPI and CR have two decimals. With the option **Show the EVM chart**, each item is shown on its own instead, with its table and its chart.

In a project with baselines, the values are calculated with the same baseline as the main page. It comes from the main page, and the option **Baseline for the EVM values** changes it. A baseline does not record the assignee, the version, the tracker or the parent issue, so **the issues are split by what they are now, and the plan comes from the baseline** (EV and AC count the issues of the baseline only, too).

- An issue whose assignee (or version, ...) has changed counts for the one it has now, with its plan in the baseline.
- An issue added after the baseline is in none of BAC, PV, EV and AC. An item with only such issues has 0 for all the values, and "-" for SPI, CPI and CR.
- An issue deleted or excluded after the baseline is in no item, so the total of BAC can be smaller than on the main page.
- The chart (when shown) has a line for the PV of the baseline. The estimated working hours per day of the assignees are those of the issues now.

- **Versions**: calculated from the issues of this project (and its subprojects) with that target version. For a version that another project shares, the issues of the other projects are not included. Issues without a target version (including those whose target version was removed after the baseline was made) are not counted in any version, as the page says.
- **Assignees**: calculated for each assignee. Issues with no assignee are grouped as "Unassigned". The chart (when shown) has the estimated working hours per day and a line for "Basis hours of day".
- **Parent issues**: calculated from the chosen parent issue and its descendants. As on the main page, only the issues of this project and its descendant projects are counted (subtasks in other projects are not).
- **Trackers**: calculated for each tracker.

![Assignees](../../images/screenshot_assignee.png)

## Issues not started or not finished / Issues over estimate

The issues counted in the four rows below the cards of SV and CV (hidden delays and overruns). They are judged as the cards judge them, so the counts are always those of the cards. Parent issues are not listed. The pages open from the names of the rows of the cards on the main page, with the status date and the baseline of the main page. **Back** returns to the main page with the same status date and baseline.

| Page | Lists |
| --- | --- |
| Issues not started or not finished | **Overdue, not finished** (due before the status date and not finished, the oldest due date first; an issue due on the status date is not late yet and is not listed) and **Past start, not started** (past the start date, but the status on the status date is still the default status of the tracker; the oldest start date first) |
| Issues over estimate | **Over estimate, finished** and **Over estimate, not finished** (the spent time until the status date is more than the estimate), in the order of the issue numbers |

With a baseline, only its issues are counted (as in SV and CV), and its start dates, due dates and estimated time judge them. The name of the baseline ("None" when no baseline is used) is next to the status date. A value of the issue now that differs from the baseline is shown in bold as "baseline -> now", in the "late" color of the color scheme. An issue without a due date is compared with the due date of its target version: when that date has changed, "due date in the baseline -> due date of the version now" is shown.

## Columns of the issue lists

The pages with lists of issues (Issues not started or not finished, Issues over estimate, Parent issues with estimated time, Excluded issues and Baseline variance details) all have the same columns.

| Column | Contents |
| --- | --- |
| # | Number of the issue (a link to it) |
| Project | Project of the issue (issues of descendant projects are listed too) |
| Parent | The mark **Parent** for an issue with children, or **Parent with estimate** in the color of a warning when it holds estimated time of its own. The page of the excluded issues has no marks |
| Parent task | Number of the parent issue (a link to it) |
| Version, Subject, Assignee, Status, Start date, Due date, Estimated time | The values of the issue now |
| Earned value until the status date (EV) | EV of the issue until the status date, in hours. For an issue of the calculation, it is what the issue adds to the EV of the page (calculated with the estimated time of the baseline on the pages that use one). The EV of an excluded issue, or of an issue added after the baseline, is not in the total |
| Spent time until the status date (AC) | Spent time logged on the issue until the status date |

- The widths of the columns do not depend on what the lists hold. Only the version and the subject get wider with the window (up to a Full HD display). A version or a subject that does not fit in its column is cut with "…"; point at it with the mouse to see all of it. It is not cut in print
- The AC is "N/A" for the issues of a project where you may not view the spent time
- For a role that may view its own spent time only, the AC is still the total of all users, and a note above the lists says so
- The excluded issues and the lists of the baseline variance are in the order of the issue numbers

## Updating issues from the lists

On the pages with lists of issues (Issues not started or not finished, Issues over estimate, Parent issues with estimated time, Excluded issues and Baseline variance details), the issues are updated as in the issue list of Redmine.

- Select issues with the check boxes at the left of the rows. The check box of the heading selects all issues of that list. Issues of several lists of a page can be selected together
- Right click, or the "…" button at the end of a row, opens the menu of Redmine (change the status, assignee, target version and so on, or bulk edit). What you can do follows your permissions in Redmine. Delete is not in the menu
- A value changed from the menu brings you back to the same page. After an update on the **Bulk edit** screen you are taken to the issue list of the project, as from the roadmap of Redmine
- After an update, the EVM values and the lists show the new contents (baselines do not change)

## When you use baselines

When you work with baselines, **making the baseline again whenever the plan changes** is what keeps the evaluation of the project right. When you add issues or change the plan (due dates, estimated time), make a new baseline (or delete the added issues if they are not needed).

With a baseline, the plugin assumes that **you make a new baseline as soon as possible after the plan changes**. Until then, BAC and PV do not reflect the added issues, or the changed dates and estimated time.

Without it:

- BAC, PV, EV and AC count the issues of the baseline only, with the estimated time of the baseline. **The progress and the spent time of the issues added after the baseline are in none of the values.** The project can be treated as finished while the added issues are still open (ETC, EAC, VAC and TCPI are "-", and the vertical line of the chart is at the finished date)
- When an issue of the baseline is moved to another project (not a sub project) or deleted, it stays in BAC and PV but is not in EV and AC, so SV and CV look worse than they are. Make a new baseline in this case too
- When every issue of the baseline has been moved or deleted and no other issue can be calculated, no value is shown: the page says that there is no data
- The hidden delays and overruns (the rows below the cards and their lists) are judged with the start dates, due dates and estimated time of the baseline. The issues added after the baseline are not shown, also when they are late (see them in the added issues of the variance from the baseline). When they differ from the plan now, an issue can be shown late when it is not, or the other way round

When the top line of the card "Baseline variance" of the main page has the color of "late" and the card has a warning icon, the plan differs from the baseline. Look at it through the items marked "Changed" on the card, and correct it.

## Parent issues with estimated time

The issues of the project (and of its sub projects) that have children and estimated time of their own. A parent issue is a heading for its children, which carry the work, so it should not hold estimated time. The page lists them with the count and the total hours, and says what to do: move the work to a child issue and empty the estimated time of the parent. The hours are counted in BAC and PV as they are, so the values do not change until you do. The page opens from the warning band of the main page (it is not shown when there is no such issue). **Back** returns to the main page.

## Excluded issues

The issues of the project that are not in the calculation. An issue is listed when either is true:

- It has no start date
- It has no due date, and its target version has no date either

Issues with no estimated time are not listed here (they are in the calculation as 0 hours).

With a baseline, the issues of the baseline are counted in EV and AC even when they are listed here (the page says so).

## Baseline variance details

Opened from an item marked "Changed" on the card "Baseline variance" of the main page. Compares the baseline in use with the current issues and shows three lists:

| List | Content |
| --- | --- |
| Changed issues | Issues whose start date, due date or estimated time has changed |
| New issues | Issues that entered the calculation after the baseline |
| Removed issues | Issues in the baseline that are no longer in the project or its subprojects (moved to another project; listed only for those who can see the issue; deleted issues cannot be shown) |

An issue of the baseline whose start date or due date has been emptied is in Changed issues (it is still counted in EV and AC).

An issue without a due date is compared with the due date of its target version (the baseline records that date too). It is not a difference as long as the date of the version has not changed. When it has changed, the due date column shows "due date in the baseline -> due date of the version now".

## Baseline setting

| Page | Content |
| --- | --- |
| Baseline history | List of baselines (name, description, status date of the baseline, BAC, start date, due date, status, author, created, updated). Status is "Latest" or "Old". The description is shown as plain text on one line, cut when it is long (the page of the baseline shows it formatted) |
| New baseline | Enter the subject (up to 255 characters), status date of the baseline and description (up to 16,000 characters; a line break counts as 2). BAC, start date and due date are filled in from the current issues |
| Baseline detail | Shows the subject, status date, BAC, start date, due date, author, update time and description. The description is formatted with the text formatting of Redmine (Textile, Markdown) |
| Edit baseline | Fix the subject, status date and description (the recorded plan of the issues cannot be changed) |

The description can have images ([Attached files and images](#attached-files-and-images)).

![New baseline](../../images/screenshot_new_baseline.png)

## Project report / Report list

| Page | Content |
| --- | --- |
| New report | Records the EVM values (in the "Unit of the large values" of the common setting) for the status date and baseline of the main page, with the report details. Shows the difference from the previous report. The report details can have up to 16,000 characters (a line break counts as 2) |
| Report list | List of reports (newest status date first), with the unit of the values |
| Show report | Shows the status date, the baseline and the author, the table of the EVM values (this report, the previous one and the difference), and the report details, formatted with the text formatting of Redmine (Textile, Markdown) |
| Edit report | Fix the report details, or delete the report |

## Attached files and images

The description of a baseline and the text of a project report can have the attached files of Redmine. The limits of size and extension are those of **Administration > Settings > Files**.

- **Paste and drag & drop**: paste an image into the text box of the new or edit page, or drop it there. It is attached and the markup of the image is inserted into the text.
- **Choose files**: attach files with **Files** below the text box. To show an image in the text, write `!filename!` (Textile) or `![](filename)` (Markdown). Files that are not images can be attached too.
- **Display**: the page of the baseline or report shows the images in the text, and the list of the files below it. The list pages do not show them.
- **Delete and describe**: on the list of files of the page of the baseline or report.
- **Permissions**: those who can see the baseline or report see its files. Adding and deleting need the permission to manage baselines or to create and edit project reports. In a closed project the files can only be seen.
- **Carried over to the next report**: the text box of a new report starts with the previous text (with that of the report of the same status date, if there is one). When you create it, the files of that report and of the previous one whose names the text uses are attached to the new report too. Deleting one of the two keeps the other.
- Deleting a report or baseline deletes its files, and so does replacing a report by a new one of the same status date.

## Common setting

A setting for each project. The page to create it opens the first time you open the EVM tab.

| Field | Content | Allowed values |
| --- | --- | --- |
| Basis hours of day | Hours per day, used to convert hours into days | more than 0, up to 24 |
| Exclude non-working days | Leaves the non-working days of Redmine ("Non-working days" in **Administration > Settings > Issue tracking**) and the public holidays (holidays gem) out of the working days | checkbox |
| Regions to get a holiday | Region of the public holidays (holidays gem) | choose from the list |
| ETC calculation method | Optimistic / Normal / Pessimistic | one of them (required) |
| Show forecast line | Shows forecast lines in the EVM chart | checkbox |
| SPI / CPI / CR threshold (late) | Values at or below this are late | more than 0, up to 0.99 |
| Caution of SPI / CPI / CR | Values below this (and above the late threshold) need caution. Empty: `0.95` | more than the late threshold, up to 1.0 |
| SV / CV threshold (late) and caution | In hours (h). Values at or below the late threshold are late, values below the caution threshold need caution. Empty: late `-16`, caution `-8` (shown pale in the empty fields) | numbers from -1,000,000 to 0 (the caution threshold is greater than the late one). A positive value cannot be saved |
| Color scheme | Colors used for the judgement (cards, cells of the tables, performance chart) and for the PV, EV and AC lines of the EVM chart: Standard / For color vision deficiency / Monochrome | choose from the list |
| Unit of the large values | Hours / Days. The unit of the cards, of the breakdown tables and of the new project reports (see [what happens to the reports](advanced.md#things-to-know) when you change it) | one of them |

![Common setting](../../images/screenshot_common_setting.png)

## Project overview page

For projects with a common setting, the overview page shows those who have the **View EVM** permission an EVM summary as of today (status date, baseline name, BAC, PV, EV, AC, SV, CV, SPI and CPI). The upper row is in hours, the lower row in days. The magnifier icon at the right of the heading (**Open EVM**) opens the main page of the EVM. Without a common setting, it says "You need to do the initial setup of the EVM plugin". The box is not shown to those without the permission, or in a project without the EVM module.

## Activity and search

Creating and updating baselines and project reports appear in Redmine's **Activity**. **Search** finds baseline subjects and descriptions, and report details. Those of closed projects are included.
