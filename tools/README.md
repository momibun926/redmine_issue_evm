# tools

Tools for working on the plugin. They are not used by Redmine when the plugin runs: they are run
by hand, in a development environment. (The rake tasks of the benchmark are in
`lib/tasks/evm_benchmark.rake`, because Redmine reads the rake tasks of a plugin only from
`lib/tasks`; that file loads the classes below.)

## benchmark — how long the EVM calculation takes

Measures the calculation of the pages with a project of many issues, in a **development**
environment (the tasks stop in production). It made the numbers of the performance work of
version 7.0.4 (1000 issues, PostgreSQL).

```
bundle exec rake redmine_issue_evm:benchmark:seed[1000] RAILS_ENV=development
bundle exec rake redmine_issue_evm:benchmark:run RAILS_ENV=development
bundle exec rake redmine_issue_evm:benchmark:stages RAILS_ENV=development
bundle exec rake redmine_issue_evm:benchmark:cleanup RAILS_ENV=development
```

* `seed[n]` makes the project `evm-benchmark` with n issues (parents with children, journals of
  the done ratio, time entries, versions and a baseline). The leaf issues are given in turn to 5
  assignees (users `evm-benchmark-user-1` to `-5`, members of the project; one issue in eight has
  no assignee) and to every tracker of the project, so that the pages by assignee and by tracker
  have as many items as a real project. The random numbers have a fixed seed, so the data is the
  same every time. No other project is touched.
* `run` prints the number of SQL queries, the time and the CPU time of the project overview, the
  main page (with the delays and overruns of the cards of SV and CV), the pages of those issues
  (`risk_pages`: the issues not started or not finished, and over their estimate) and the
  breakdown pages (versions, assignees, trackers, and parent issues with a few and with all of
  them selected), with and without the holidays and the baseline (`REPEAT=5` changes how often
  each case is measured; the fastest is printed).
* `stages` prints the same for each step of the main page (reading the issues, the costs and the
  baseline, the EV, AC and PV calculations, the data of the charts, the counts, and the delays
  and overruns of the cards of SV and CV).
  `HOLIDAYS=off` and `BASELINE=no` change the case.
* `cleanup` deletes the project and everything in it, and the five users.

The views are not rendered: what is measured is what the controllers calculate.

## screenshots — the pictures of `images/`

Takes the screen samples of the README and of the user guide again, from a Redmine of its own
(**not** from a Redmine with data of your own: `reset.sh` deletes the database).

1. Set up a Redmine 7 with this plugin, SQLite and puma: `config/database.yml` with
   `production: {adapter: sqlite3, database: db/redmine.sqlite3}`, `Gemfile.local` with
   `gem "puma"`, then `BUNDLE_WITHOUT=development:test bundle install` and
   `bundle exec rake generate_secret_token`.
2. `REDMINE_ROOT=/path/to/redmine tools/screenshots/reset.sh` — makes the database again with the
   sample data (the project "E-commerce Site", seen on 2026-12-16), compiles the assets and
   starts the server on `127.0.0.1:3000`.
3. `python3 tools/screenshots/shoot.py screenshot_main1 screenshot_explanation ...` — takes the
   pictures with Playwright and Chrome, 1920 px wide, into `OUT` (the environment variable
   `EVM_SHOT_OUT`, a folder ending with `/`, or the default at the top of the script). The names
   are those of `images/` (`screenshot_overrun` is the page of the issues over their estimate).
4. Copy the pictures into `images/` and look at them before committing.

When the stylesheet or the script of the plugin changes, `reset.sh` compiles the assets again:
the server has to be started again as well, or the old ones are in the pictures.
