# Testing

How to run the tests of the plugin and how to add one, for those who run them for the first time.
For the rules of a pull request, see [CONTRIBUTING](../../CONTRIBUTING.md); for how the code is
built, see [Architecture](architecture.md).

[日本語](testing_ja.md)

* [1. What you need](#1-what-you-need)
* [2. Prepare the test database (once)](#2-prepare-the-test-database-once)
* [3. Run the tests](#3-run-the-tests)
* [4. Where the tests are](#4-where-the-tests-are)
* [5. Shared helpers](#5-shared-helpers)
* [6. Writing a test](#6-writing-a-test)
* [7. When GitHub Actions fails](#7-when-github-actions-fails)

## 1. What you need

* A Redmine 7.0 checkout (GitHub Actions uses Redmine 7.0.4, Ruby 4.0, PostgreSQL and MySQL).
* The plugin in `plugins/redmine_issue_evm` of that Redmine.
* A database for the tests. GitHub Actions uses PostgreSQL and MySQL; SQLite is enough on your
  machine.

The tests are those of Redmine's test environment (Minitest, `ActiveSupport::TestCase`,
`Redmine::ControllerTest`, Redmine's fixtures), so they always run from the **Redmine folder**,
never from the plugin folder.

## 2. Prepare the test database (once)

1. Add a `test` database to `config/database.yml` of Redmine. For example, with SQLite:

   ```yaml
   test:
     adapter: sqlite3
     database: db/redmine_test.sqlite3
   ```

2. Install the gems **with** the test group (do not set `BUNDLE_WITHOUT=test`):

   ```bash
   bundle install
   ```

3. Make the tables of Redmine and of the plugin:

   ```bash
   bundle exec rake generate_secret_token
   RAILS_ENV=test bundle exec rake db:create db:migrate redmine:plugins:migrate
   ```

When a later version of the plugin adds a migration, run `redmine:plugins:migrate` again with
`RAILS_ENV=test`.

## 3. Run the tests

All of them, the same way as GitHub Actions (a few minutes):

```bash
RAILS_ENV=test bundle exec ruby -Itest -e 'Dir["plugins/redmine_issue_evm/test/**/*_test.rb"].sort.each { |f| require File.expand_path(f) }'
```

`RAILS_ENV=test bundle exec rails test plugins/redmine_issue_evm/test` and
`bundle exec rake redmine:plugins:test NAME=redmine_issue_evm` run them too.

One file:

```bash
RAILS_ENV=test bundle exec ruby -Itest plugins/redmine_issue_evm/test/unit/lib/calculate_pv_test.rb
```

One test of a file (by name, or by a part of the name between slashes):

```bash
RAILS_ENV=test bundle exec ruby -Itest plugins/redmine_issue_evm/test/unit/lib/calculate_pv_test.rb -n test_today_value_is_the_cumulative_pv_on_the_basis_date
RAILS_ENV=test bundle exec ruby -Itest plugins/redmine_issue_evm/test/unit/lib/calculate_pv_test.rb -n "/state/"
```

GitHub Actions also runs RuboCop, `bin/rails zeitwerk:check` and a check in a real browser
(`test/system/evm_pages_check.rb`, needs Google Chrome); see
[CONTRIBUTING](../../CONTRIBUTING.md#coding-style) for how to run them.

GitHub Actions runs them in 4 processes, with the environment variable `PARALLEL_WORKERS=4`. You can set it on your machine too (Rails makes a test database for each process, so the database user must be allowed to create one). It does not make a machine with one CPU faster.

Do not run two test runs at the same time on one SQLite database: they share it.

## 4. Where the tests are

| Folder | What it tests | Base class |
| --- | --- | --- |
| `test/unit/lib/` | The EVM calculation (`CalculatePv`, `CalculateEv`, `CalculateAc`, `CalculateEvm`), the working days, the charts, the queries (`IssueDataFetcher`), the hidden risks and the other modules of `lib/`. | `ActiveSupport::TestCase` |
| `test/unit/helpers/` | View helpers. | `ActionView::TestCase`, `ActiveSupport::TestCase` |
| `test/unit/` | Models, the language files (`locales_test.rb`), permissions, indexes, project deletion. | `ActiveSupport::TestCase` |
| `test/functional/` | Controllers and pages: what a page shows, parameters, permissions, links. | `Redmine::ControllerTest` |
| `test/integration/` | Moving between pages; `api/` is the REST API (`/projects/:id/evms.json` and `.xml`). | `Redmine::IntegrationTest`, `Redmine::ApiTest::Base` |

A file is run only when its name ends with `_test.rb`. The helpers below have other names.

## 5. Shared helpers

| File | What it gives |
| --- | --- |
| `test/test_helper.rb` | Loads Redmine's `test/test_helper.rb`. Every test file requires it (directly or through a helper). It turns off the notification mails in the tests of the plugin (`Setting.notified_events = []`), to save time. A test of a mail sets `notified_events` itself. |
| `test/unit/lib/evm_calculation_test_helper.rb` | `FakeIssue` and `FakeJournal`: plain Ruby stand-ins for an issue and a done ratio change, so that the calculation can be tested without the database. A module prepended to `CalculateEv` makes it read the journals from them. `EvmCalculationBuilder` makes a `CalculateEvm` of them (`build_evm`). |
| `test/functional/evm_functional_test_helper.rb` | `EvmFunctionalTestSupport`: the fixtures the pages need, `sign_in_as_project_member` (user 2 with every permission of the plugin), and `create_evm_scenario_project`, a project with **fixed dates**. |
| `test/integration/api/evms_api_test_helper.rb` | `EvmsApiTestSupport`: the scenario project with a setting, and the expected values of the REST API. |
| `test/unit/lib/issue_data_fetcher_scenario.rb` | Issues for the query tests: issues that are counted and not counted (no due date, version without a due date, no start date), parents and children, a subproject, an unrelated project. |
| `test/unit/evm_plugin_records_helper.rb` | Makes and counts the plugin's records of a project (for the tests of project deletion and cleanup). |

The scenario project of `create_evm_scenario_project`, used by most page tests:

| | Plan | Done | Spent |
| --- | --- | --- | --- |
| Issue 1 | Mon 2026-01-05 to Fri 2026-01-09, 40 h | 50% on 2026-01-07 | 8 h on 01-06, 8 h on 01-07 |
| Issue 2 | Mon 2026-01-12 to Fri 2026-01-16, 20 h | closed on 2026-01-14 | 4 h on 01-13 |

With the basis date Thu 2026-01-08 and no baseline: BAC 60 h, PV 32 h, EV 20 h, AC 16 h.

## 6. Writing a test

* **Pick the lowest level that can show the change.**
  * A calculation (a formula, the days, a chart series) → `test/unit/lib/` with `FakeIssue`.
    These tests are fast and need no records.
  * Which issues or hours are read from the database → `test/unit/lib/` with real records
    (see `issue_data_fetcher_test.rb`, `calculate_evm_queries_test.rb`).
  * What a page shows, its parameters or permissions → `test/functional/` with
    `EvmFunctionalTestSupport`.
  * The REST API → `test/integration/api/`.
  * Values that change as the issues change over the days (progress, plan changes,
    reopening) → `test/functional/evms_controller_state_change_scenario_test.rb`, which
    moves the clock and updates the issues day by day. Add a story there.
* **Fix the dates.** The dates of Redmine's fixtures are relative to today, so do not use them for
  EVM values. Use the scenario project (or make issues with fixed dates) and freeze the time:

  ```ruby
  travel_to Time.utc(2026, 1, 8, 12, 0, 0) do
    get :index, params: { project_id: @project.id }
  end
  ```

  or give the basis date as a parameter (`basis_date: "2026-01-08"`).
* **Working days and holidays.** Change Redmine's non-working days with
  `with_settings(non_working_week_days: %w[6 7]) { ... }`. The public holidays are cached for the
  whole process: a test that replaces `Holidays.on` calls `EvmWorkingDays.clear_holiday_cache!` in
  `setup` and `teardown` (see `evm_working_days_test.rb`).
* **New text on a page.** Add the key to every language file; `locales_test.rb` then checks them.
  In a functional test, check the text with `l(:the_key)` rather than the English words.
* **Name a test by what it checks**, as a sentence:
  `test_state_is_overdue_once_basis_date_passes_due_date`.
* **Write the expected numbers in the test**, with a comment that shows how they come
  (for example, `# 2.0/day for Jan 1-3 (6.0) + 2.0 on Jan 3 (2.0)`). Do not compute the expected
  value with the code that is tested.

## 7. When GitHub Actions fails

1. Open the **Actions** tab of the repository, then the failed run, then the failed step
   (RuboCop, Autoload check or Tests).
2. For a test, the log names the file, the test and the line. Run that file on your machine
   (see [3](#3-run-the-tests)), fix it, and push again.
3. You can start a run by hand from the same tab (**Run workflow**).
