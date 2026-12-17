# Changelog

日本語: [CHANGELOG_ja.md](CHANGELOG_ja.md)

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
* The choice "Not use" of the baseline is removed from the main page (`baseline=none` of the REST API still works). See "Important changes" of the README.
* New label keys in the 6 locales (cs, en, es, ja, pt, zh), for example `label_back_to`, `label_open_evm`, `label_nav_baseline_history` (it replaces `label_nav_baseline_setting`).
* Fixed: the EVM box on the project overview was not shown (the hook is loaded in `init.rb`).
* Fixed: the indicator tables are marked with the class `evm-indicator-table` instead of an id (a custom stylesheet that used the old id must be changed).
* Inside: `EvmUtil` is split into `EvmWorkingDays` and `EvmBaselineVariance`; `EvIssueReader`, `EvmBackUrl` and view helpers are added; the script of the option field is `evm_option_field.js`; the tests are rewritten (about 600 tests); RuboCop runs with `NewCops: enable`.

## 7.0.2

See the history of the repository.
