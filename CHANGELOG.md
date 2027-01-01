# Changelog

日本語: [CHANGELOG_ja.md](CHANGELOG_ja.md)

## 7.0.8 (2027-01-01) - a security fix, values calculated before rounding, and the forecast finish date from TEAC

**Everyone on 7.0.7 or earlier should upgrade**: this version fixes a security problem (see "Security").

**Upgrading from 7.0.7 needs the following.** Read [Upgrading](docs/en/upgrading.md) for the details.

1. Back up the database
2. `bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm RAILS_ENV=production` (migrations 014 and 015)
3. `bin/rails assets:precompile RAILS_ENV=production` if you use it (the stylesheet and the scripts changed)
4. Restart Redmine and clear the cache of your browser

**EVM values change.** Check "Changes of the values".

### Security

* The main page and its CSV export could calculate with a baseline of another project, so that values of that project could be seen. The baseline is now taken from the project of the page only, and any other one is "not found" (404).

### Migration

* `014_remove_unused_columns` removes `evmbaselines.state`, `evmbaselines.update_id` and `project_evmreports.create_user_id`, which were not used. The author of the reports written by old versions is copied to `author_id` first, so that it can now be shown on them.
* `015_remove_old_display_options_from_evmsettings` removes `view_performance` and `view_issuelist` of the common setting, which have not been used since 7.0.3.
* **To go back to 7.0.7**, run `bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm VERSION=13 RAILS_ENV=production` **before** you replace the files of the plugin. The columns come back, but the saved values of `state`, `view_performance` and `view_issuelist` do not.

### Changes of the values

* **A done ratio set when an issue was created is earned in EV** on the day the issue was created (EV was 0 until the ratio changed). An issue whose ratio was lowered to 0 later keeps its EV on earlier status dates. The actual start date can be the day of the creation.
* **The planned start and due date come from the issues with estimated hours** (more than 0), and stay as they are on days off. SAC, ES, AT, TV, TPI, TEAC, TVAC, the state, the rest days and the forecast finish date can change.
* **The forecast finish date is TEAC working days from the planned start date**, not before the status date. It can be much later than before for an overdue project. Before the planned start date it is the due date, and after the plan was finished it is the finished date.
* **The indicators are calculated from the values before they are rounded**: SPI, CPI, CR, TCPI, SV, CV, ETC, EAC, VAC, ES, TPI and TEAC (and TVAC from it). They can differ from 7.0.7; ETC, EAC and VAC can differ a lot when CPI is small. SV and CV can differ by 0.1 from EV - PV and EV - AC of the values shown. The values of the performance chart between two records change, and each value is now reached on the day of its record.
* **TCPI has two decimals**, and is "-" (null in the REST API) when BAC is 0 or EV is over BAC.
* When BAC is 0, ES, TV and TPI are "-" (null), and the plan is not treated as finished.
* Before the planned start date TPI is "-" (null).
* The status date ends in the time zone of the user. West of UTC, changes made late on the status date are now in EV; east of UTC, the delays and overruns of the cards of SV and CV no longer take changes of the first hours of the next day.
* Without a baseline, the breakdown by parent issue no longer counts subtasks in projects other than the project and its descendants.
* The CSV export has the values of the status date and the baseline shown on the page. It had the values of today and of the latest baseline.

### Changed

* The baseline and the project report are pages to read: the description and the text are formatted with the text formatting of Redmine, and on the report the table of the EVM values comes first.
* The link to the CSV export of the main page is at the bottom of the page, not inside a tab.
* The status date must be between 2000-01-01 and 2099-12-31. Out of this range the pages use today, and the REST API answers 422.
* The status date and the description of a baseline are required by the server too. An old baseline without them asks for them when it is edited.
* The start and due dates and the BAC on the pages of the baselines are decided as those of the plan of the EVM calculation.
* The chart and the CSV no longer go back to an old creation date.
* The EVM box of the project overview page shows SPI and CPI with two decimals, and SV, CV, SPI and CPI with the colors of their judgement.
* The page of the breakdown by version notes that issues without a target version are in no item.

### Fixed

* Since 7.0.7, the CSV could end before the status date and leave out spent time. It could also still run past the status date to the date an issue was closed.
* A project, or an item of a breakdown, whose EV had reached BAC could be treated as not finished, because sums of decimal fractions are not exact. It now shows the finished date.
* The EVM pages could fail with a date in a year without holiday data.
* The status date proposed for a new baseline could be yesterday or tomorrow for the user.
* A chart could be drawn in an element that had already left the page.

### Documentation

* The permissions to view, estimated hours on parent issues, and the EV of reopened issues are explained.

### Other

* For developers: only the routes of the actions that exist are defined (the URLs of the pages, the REST API and the CSV do not change). GitHub Actions runs the tests with MySQL too, every week against the development version of Redmine, checks the pages in a real browser, checks the Markdown files, and uses `actions/checkout` v7. `AGENTS.md` has the instructions for AI coding agents.

## 7.0.7 (2026-12-31) - calculation by the baseline, and the values that cannot be calculated

**Upgrading from 7.0.6 needs the following.** Read [Upgrading](docs/en/upgrading.md) for the details.

1. `bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm RAILS_ENV=production` (migration 013)
2. `bin/rails assets:precompile RAILS_ENV=production` if you use it (the stylesheet and the scripts changed, and there is a new stylesheet)
3. Restart Redmine and clear the cache of your browser
4. **Give the permission "Edit Project report" to the roles that write project reports** (they cannot create, edit or delete reports until then)

**EVM values change.** Check "Changes of the values" if your projects use baselines, or have a PV or AC of 0.

### Migration

* `013_add_evm_unit_to_project_evmreports` adds a column that records the unit (hours or days) of the values of a project report. The reports that are already there get "days". It can be rolled back (`VERSION=12`, which drops the recorded units).

### Changes of the values

* **With a baseline, EV and AC count the issues of the baseline only**, and EV uses the estimated time of the baseline. EV, AC, SV, CV, SPI, CPI, CR, the completion ratio and the forecasts change in a project whose plan differs from its baseline (the REST API and CSV too).
* **The breakdowns by version, assignee, parent issue and tracker use the same baseline as the main page.** Their BAC, PV, SV, SPI, CR and completion ratio change in a project with a baseline. They have the option "Baseline for the EVM values" and the PV line of the baseline on the chart.
* **With a baseline, its issues are counted in EV and AC even when their start date or due date has been emptied** (BAC and PV stayed, and EV and AC became 0). The breakdowns and the lists of the issues not started or not finished and over estimate do the same. The baseline variance shows them as modified, and the page of the excluded issues has a note. Issues moved or deleted are treated as before.
* With a baseline, the hidden delays and overruns (the rows of the SV and CV cards and the counts of the links) and the lists of the issues not started or not finished and over estimate have the issues of the baseline only.
* **A value that cannot be calculated is "-" instead of 0** (null in the REST API) and is not judged: SPI when PV is 0, CPI when AC is 0, and CR when either is. When CPI is "-" or 0, ETC, EAC and VAC are "-" with every formula, and the lines of the EAC and of the forecast of AC are not drawn. When only CR cannot be calculated, ETC, EAC and VAC are calculated with formulas 1 and 2 if there is a CPI.
* TEAC and TVAC when TPI is 0, TCPI once AC has reached BAC, and TPI of a project finished before its planned start are "-" (null) too. They were 0, negative or "Infinity".
* **Clients of the REST API must accept null.**

### Changes of the permissions

* The permission of the project reports is **split into "View Project report" and "Edit Project report"**. After the upgrade the roles can only view them.
* "Edit Baseline", "Edit Common Setting" and "Edit Project report" can be given to members only. When the non-member or anonymous role already has them, save that role again to remove them.
* The EVM box of the project overview page is shown only to those who have the permission to view the EVM, and not in a project without the EVM module.
* The EVM pages, the baselines and the project reports of closed projects can be viewed (read only).

### Added

* The **five issue lists have the same columns**, with a mark of the parent issues (not on the list of the excluded issues), a link to the parent, and EV and AC until the status date. With a baseline, the lists of the issues not started or not finished and over estimate also show "baseline -> now". Long version names and subjects are shortened with "…". AC is "N/A" without the permission to view the spent time, and a role that sees only its own spent time gets a note that the values are of everybody. The lists of the excluded issues and of the baseline variance are in the order of the issue numbers.
* The main page prints (or saves as PDF) on two pages of A4 landscape: the cards and the EVM chart.
* The breakdowns compare the selected items in one table when the charts are not shown.
* A project report saves its values in the unit of the common setting ("Unit of the large values", hours by default), and the unit is shown on the form, the list and the report. The difference to a previous report of another unit converts the unit first.

### Changed

* The status date and the baseline are always shown beside the title of the page; a long baseline name is shortened. The pages of the parent issues with estimated time, of the excluded issues and of the baseline variance show the status date too.
* "Baseline variance" of the main page is a card like the period of the project. Its items marked as changed link to the details, and the rows of the SV and CV cards to the lists of the issues. The sentence of the state of the project ("In progress" and so on) is gone.
* The line of the daily EAC is hidden at first and shown by a click on the legend; a day with no EV or AC has no value. The line of the EAC has long dashes.
* The look of the pages: shapes of the points and a text for screen readers on the charts, the color scheme applies to the lines, darker forecast lines, reduced motion, the "?" explanations open by a click, numbers aligned to the right, wrapping and horizontal scrolling on narrow screens.
* The color scheme applies to the lists, baselines, reports and the common setting too. SPI, CPI and CR of the breakdowns have two decimals.
* The dates of the EVM and ES tables, of the overview page and of the forms of baselines and reports use the date format of Redmine.
* "Basis date" is "status date" in English (the error message of the REST API changes too). Some wording in English, Japanese, Spanish, Portuguese and Chinese is improved.
* The row of the baseline name is gone from the tables of the tabs, and the box "Status date" of the common setting is "Working days and hours".
* The counts of the breakdown by version count versions of the same name of different projects separately.
* The main page, the history of the baselines and the breakdowns (the parent issues with all selected, above all) are faster.

### Fixed

* A page failed with work done and an SPI of 0.00, or with a time entry of 0 hours.
* The breakdown pages failed when an item was selected in a project without a common setting. They lead to the setting now.
* The forecast finish date of an overdue project used the largest EV there had been, instead of the EV on the status date (too early after a done ratio was lowered).
* The forecast finish date was the last date with EV, a past day, when the completion ratio rounded to 100.0% with work still left.
* The pages of the reports failed in a project without a common setting.
* The breakdowns by assignee and by tracker accept only the assignees and trackers that the page offers (404 otherwise). Before, the name of any user could be seen by changing the URL.
* The baseline variance showed issues moved to another project to users who may not see them.
* Issues planned on the due date of their version were listed as modified although their plan had not changed, and a due date was shown as "date -> (empty)".
* Two reports of the same status date could remain.
* A report accepted a baseline of another project, a value that is not a number and a status date that is not a date. The common setting accepted a region that is not offered.
* "Current / old" of the list of the baselines was shown in the language of the user who saved the baseline.
* The body of a report looked editable on the page that shows it.
* The explanation of the terms had DELAY, which no page shows, and lacked TCPI.
* "1 issues" in English and other languages, and "1 days" and "1 issue(s)" of the main page.
* The CSV ran to the dates of EV and AC after the status date, and the actual start date could be a date after it.
* The form of a new report showed 0 or "Infinity", or failed, when a value in its URL was not a number. The status date of a saved report cannot be changed.
* The judgement overflowed its card and the title wrapped to two lines on narrow screens.
* The explanation of TV, "Select tracker" and the word for the reports on the common setting in Czech, and the explanation of CR in Chinese.

### Documentation

* A new page, "When a value is bad".
* The README says what to know before using the plugin, including projects with descendants and the use of baselines (make a new baseline soon after the plan changes, also after moving or deleting issues).
* The performance chart is described correctly: days without a record are filled with a straight line.

### Other

* For developers: `rake redmine_issue_evm:userope:create_full` makes data with every case to check on the screens (development only). Dependabot checks the parts of GitHub Actions every month.

## 7.0.6 (2026-12-22) - update issues from the issue lists

**Upgrading from 7.0.5: no migration.** Replace the files and restart Redmine.

### Added

* The **issue lists of the plugin's pages** (issues not started or not finished, issues over estimate, parent issues with estimated time, issues excluded from the calculation, and the baseline variance) are updated in the same way as the issue list of Redmine: check boxes, and the context menu of Redmine (right click, or the button at the end of a row). Issues can be selected from several lists of one page. A change made from the menu comes back to the same page; an update on the **Bulk edit** page goes to the issue list of the project, as from Redmine's roadmap. Deleting is not in the menu. The permissions are those of Redmine.

### Other

* For developers: `rake redmine_issue_evm:userope:create` and `cleanup` make and delete data for checking the screens by hand (development only, see `tools/README.md`).

## 7.0.5 (2026-12-21) - the delays and overruns that the totals hide, the pages of their issues, and the earned schedule

**Upgrading from 7.0.4: a migration is required.** Run `bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm RAILS_ENV=production`, then restart Redmine (and run `bin/rails assets:precompile RAILS_ENV=production` if you use it, because the stylesheet changed). Clear the cache of your browser.

**Check the common setting of your projects** (see "Changed"): the default caution thresholds changed, and a positive threshold of SV or CV is no longer accepted.

### Migration

* `012_add_unique_index_to_evmsettings` makes the index on `evmsettings.project_id` unique: a project has one EVM setting. **The migration stops, and changes nothing, when a project already has two or more settings**: it does not choose which one to delete. The error message names the projects; keep one setting for each of them, delete the others and migrate again. It can be rolled back (`VERSION=11`).

### Added

* The cards of **SV and CV** show the delays and overruns that their totals can hide. SV and CV are sums over the issues, so an issue that is late is offset by one that is ahead, and an issue over its estimate by one under it: the total can look good while a dangerous delay is there. Two rows on each card count those issues on their own, with their total in the unit of the setting: SV "Overdue, not finished" and "Past start, not started", CV "Over estimate, finished" and "Over estimate, not finished". A row stands out only when the card is judged good although it has such an issue. The status on the basis date is read from the history of the issue; with a baseline, the start date, due date and estimated time of the baseline are used. Parent issues are not counted.
* A new page, **Issues over estimate**, lists the issues with more spent time until the basis date than their estimate, finished and not finished, with a column of the spent time until the basis date. Each row of the CV card links to its list.
* A page that lists the pages of the plugin, with a site map and a diagram of the moves between them, in the user guide (`docs/en/screens.md`), and the basis of the calculation in "Reading EVM" (`evm-basics.md`).

### Changed

* **The default caution thresholds** (when the field is empty): SV and CV **−8 h** (was 0), SPI, CPI and CR **0.95** (was 1.0). **A project that leaves the caution fields empty is judged differently**: for example, an SPI of 0.97 was "Slightly behind" and is now "On track". **A setting with a late threshold of SV or CV at −8 or above and an empty caution field cannot be saved as it is any more**: the caution field gets the error "must be greater than" the late threshold. Enter a caution value to save it.
* **The thresholds of SV and CV** (late and caution) accept only zero or negative values: SV and CV below zero are behind the plan or over the budget, so a positive threshold judged a project ahead of the plan as late. **A setting that has a positive value now gets an error the next time it is saved.** The error names the field as the page does ("SV (late)" and so on).
* "Incomplete issues" is now **Issues not started or not finished**, with two lists: overdue and not finished, and past the start date but not started. Each row of the SV card links to its list. The lists are made from the same judgement as the rows of the cards, so their counts are always the same; the links of the main page show the count of the two rows of each card. **An issue due on the basis date and not finished, and a parent issue, are no longer listed** (an issue due today is not late yet). With a baseline, the issues are judged on its plan (a note says so).
* The **baseline variance band** of the main page has the color and the frame of "late", with a warning icon at its left, when BAC, the due date or the schedule differs from the baseline: the plan needs correcting (a new baseline, or the issues added taken out).
* On the page of the baseline variance, the start and due dates of a modified issue are shown as "baseline -> now", the same as its estimated time (they were "now -> baseline").

### Fixed

* **The earned schedule (ES)** is interpolated as the standard defines it: the working days before the day on which the PV goes above EV, plus the part of that day that EV has earned. It was the whole days up to the last day with the PV at or below EV, so it could be up to a day off. **ES and TV are now to 0.1 day, and TPI, TEAC and TVAC change. The `es` and `tv` of the REST API are decimals now.** A day of the plan without PV (a weekday without issues) counts as a day of the plan.
* **The forecast finish date** counts the rest of the days as working days when the holidays are left out by the setting. They were added as calendar days, so the delay looked smaller.
* The explanation of the EVM values: ES, AT, SPI and CPI ("below 1", not "1 or less"), CV and VAC (a typo) in Japanese; the completion ratio (EV ÷ BAC) in English, Czech, Spanish and Portuguese; ETC in every language (its formula follows the common setting); PV is "until the basis date", not "until today".

### Performance

* The main page reads the issues and the baseline once, and shares them between the calculation and the rows of SV and CV (they were read two or three times). With 1000 issues it reads the database 24 times instead of 30, and the rows of SV and CV take about a third less time.

### Other

* The documentation for developers: CONTRIBUTING, SECURITY, templates of issues and pull requests, the architecture, the data model and the tests (`docs/dev/`). The comments of the source were reviewed, the tests were tidied and cspell checks the spelling.

## 7.0.4 (2026-12-18) - performance, a warning for parent issues, the charts, and the explanation in a dialog

### Added

* A warning about the **parent issues that hold estimated time**. A parent issue is a heading for its children, which carry the work, so it should not have estimated time: a single issue that gets children later becomes a parent with its own hours, and Redmine overwrites its dates and its % Done from the children (with "Calculated from subtasks"), so its own work is not earned. The upper part of the main page shows a band with the count and the total hours, with a link to a new page that lists the issues. Nothing is shown when there is none. **The calculation is not changed**: the hours of a parent are counted in BAC and PV as before.

### Changed

* The **vertical axis of the EVM chart** has an upper limit. The daily EAC is very large at the start, while EV and AC are still small (7 times BAC in the 1000-issue benchmark data), and it stretched the axis so that the other lines were squeezed at the bottom. When the daily EAC goes over 1.5 times the largest value of the other lines (BAC, EAC, PV, EV, AC, ...), that value (rounded up to two digits) is the upper limit of the axis, the part above it is cut at the top of the chart, and a note is shown below the chart. Otherwise the axis is automatic, as before.
* The **horizontal axis of the performance chart** ends on the basis date (the finished date, if finished). SPI, CPI and CR have no value after it, but the axis ran to the forecast finish date, as in the EVM chart (years later for a project that is far behind), and the right side was empty.
* The explanation of the terms is a dialog that **Explanation** at the top right of the main page opens, with a box for each group of the terms in two columns, instead of the sidebar. The option "View explanation of EVM value to sidebar" is removed. It is the browser's own modal (`<dialog>`): Esc, **Close** or a click outside the box closes it.

* The tables of the indicators (the EVM and ES tabs, the breakdown pages and the project overview) are in a frame that scrolls sideways, so a table of many columns does not run out of a narrow screen. The tables themselves are not changed: they can still be copied into a spreadsheet as they are.
* The charts keep a usable height on a narrow screen: the box of the chart decides it (4.5 : 1 on a wide screen, 2.4 : 1 below 900 px and 1.6 : 1 below 600 px), instead of the fixed ratio of 4.5 : 1.
* The header of the "Complete EV" column of the indicator tables is translated (the six locales).

### Fixed

* The EV of a parent issue: a parent earns nothing of its own any more. It was credited with the estimated hours of the descendant that closed last, and that descendant is an issue of the calculation too and earns them itself, so they were counted twice (a project where the setting "Parent tasks attributes / % Done" is "independent of subtasks": with the default, "derived from subtasks", a parent has a done ratio of its own and was never credited this way). The descendant was also read in a way that depends on the database (`ORDER BY closed_on DESC`: PostgreSQL sorts NULL first, MySQL and SQLite last). **The EV, SV, CV, SPI, CPI and CR of a project that has such parent issues change.**

* The user guide says that a parent issue is a heading for its children: no dates, no assignee, no estimated time and no % Done on it, and "Parent tasks attributes" (Start date / Due date, Priority and % Done) set to "Calculated from subtasks".

### Performance

* The public holidays that were looked up (holidays gem) are kept for the whole process, not for each object of the calculation: every calculation of a page looked the same days up again.
* The descendants of the parent issues are not read at all any more (a query for each parent issue before): a parent earns nothing of its own, see "Fixed".
* The working days of the span of the issues are built once in the PV calculation, instead of the days of each issue again.
* The changes of the done ratio are read as values, not as Journal and JournalDetail records: a project has thousands of these rows and the calculation reads only the date and the new ratio of them.
* With 1000 issues (PostgreSQL, holidays on, the CPU time of the calculation of a page): the project overview takes 0.13 s instead of 0.52 s and reads the database 10 times instead of 109, the main page 0.22 s instead of 0.57 s and 18 times instead of 117 (with a baseline 0.22 s instead of 0.76 s), the breakdown by version 0.12 s instead of 0.59 s, and the breakdown by parent issue with every parent selected 1.1 s instead of 7.4 s.
* `rake redmine_issue_evm:benchmark:seed[1000]`, `:run` and `:stages` make a project with many issues and measure the calculations (development only). The tools of the plugin itself are in `tools/`: the benchmark and the scripts that take the screen samples of `images/` again (`tools/README.md`).

## 7.0.3 (2026-12-17) - a big change of the screens

**Upgrading from 7.0.2: a migration is required.** Run `bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm RAILS_ENV=production`, then restart Redmine (and run `bin/rails assets:precompile RAILS_ENV=production` if you use it, because the stylesheets and scripts changed). Clear the cache of your browser.

### Migration

* `011_add_judgement_columns_to_evmsettings` adds nullable columns to `evmsettings`: `threshold_sv`, `threshold_cv`, `caution_sv`, `caution_cv`, `caution_spi`, `caution_cpi`, `caution_cr` (float), `color_scheme`, `display_unit` (string). A null means the default value. It can be rolled back (`VERSION=10`). `view_performance` and `view_issuelist` stay in the table, but the screens do not read them any more.

### Main page (rebuilt in three tiers)

* **Plan overview**: five cards (BAC, PV, EV, AC and the period of the project) and, when a baseline is used, a band of the variance from it (BAC, due date, schedule) with the links to the details and to "New Baseline".
* **Status against the plan**: five cards (SV, CV, SPI, CPI, CR), each judged (on track / caution / late) with a color, a mark and a word.
* **Trends and details**: tabs (EVM chart, performance chart, EVM table, ES table). The EVM table is one row in four groups, with a switch of hours and days.
* Links to find the causes of delays: incomplete issues, versions, assignees, parent issues and trackers (with their counts).
* The top right has Project report (a button), Report list and Common setting, each shown only with its permission.

### Common setting

* New: the judgement of SV, CV, SPI, CPI and CR (the "caution" and "late" thresholds), the color scheme (standard / for people who find colors hard to tell apart / monochrome) and the unit of the large values (hours or days).
* "Show performance chart" and "Show incomplete issues" are removed from the page (the columns stay).

### Moving between pages

* **Back** returns to the page from which the page was opened (`back_url`, only a path inside this Redmine), and its name tells where it goes ("Back to Main"). Without `back_url` it goes to the usual page.
* The five pages to find the causes of delays (incomplete issues, versions, assignees, parent issues, trackers) are switched at the top right, without going back to the main page. A status date changed on one of them does not return to the main page.
* "Excluded issues" is a page of its own (Main and Excluded issues only).
* The variance details belong to the baseline group: they link to "New Baseline" and to the baseline history.
* After saving a baseline or a report, you move to its list with a message and the saved row highlighted. **Back** on the list goes to the main page.
* "Baseline setting" in the main page is renamed **Baseline history**. The page without data now has links to the common setting and the baseline history.
* The EVM box of the project overview has a magnifier icon at the right of its heading that opens the EVM page (the table is not changed, so it can still be pasted into Excel).

### Other changes

* Incomplete issues is a page of its own (it was a tab).
* The choice "Not use" of the baseline is removed from the main page (`baseline=none` of the REST API still works). See [Upgrading](docs/en/upgrading.md).
* New label keys in the 6 locales (cs, en, es, ja, pt, zh), for example `label_back_to`, `label_open_evm`, `label_nav_baseline_history` (it replaces `label_nav_baseline_setting`).
* Fixed: the EVM box on the project overview was not shown (the hook is loaded in `init.rb`).
* Fixed: the indicator tables are marked with the class `evm-indicator-table` instead of an id (a custom stylesheet that used the old id must be changed).
* Inside: `EvmUtil` is split into `EvmWorkingDays` and `EvmBaselineVariance`; `EvIssueReader`, `EvmBackUrl` and view helpers are added; the script of the option field is `evm_option_field.js`; the tests are rewritten (about 600 tests); RuboCop runs with `NewCops: enable`.

## 7.0.2

See the history of the repository.
