# tools

Tools for working on the plugin. They are not used by Redmine when the plugin runs: they are run
by hand, in a development environment. (The rake tasks are in
`lib/tasks/evm_benchmark.rake` and `lib/tasks/evm_userope.rake`, because Redmine reads the rake
tasks of a plugin only from `lib/tasks`; those files load the classes below.)

## benchmark — how long the EVM calculation takes

Measures the calculation of the pages with a project of many issues, in a **development**
environment (the tasks stop in production). It made the numbers of the performance work of
version 7.0.4 (1000 issues, PostgreSQL).

```bash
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

## userope — data for checking the screens by hand

Makes the project `evm-userope` anew, in a **development** environment (the tasks stop in
production), to operate the screens with (close issues, set done ratios, spend time, make
baselines).

```bash
bundle exec rake redmine_issue_evm:userope:create RAILS_ENV=development
bundle exec rake redmine_issue_evm:userope:create_full RAILS_ENV=development
bundle exec rake redmine_issue_evm:userope:cleanup RAILS_ENV=development
```

* `create` deletes the project of the last run, with everything in it, and makes it again around
  today (`DATE=2026-12-22` uses another day). No other project is touched. Redmine needs its
  default data (roles, statuses, priorities, time entry activities).
* 100 issues, each two days (weekends and holidays are not left out) and estimated at 16 hours,
  within a week before and after the day. 50 belong to 5 versions (10 each), 25 are the children
  of 5 parents (5 each) and 25 have neither, so the project has 105 issues. 3 assignees (users
  `evm-userope-user-1` to `-3`) and 5 trackers in turn (when Redmine has fewer than 5,
  `Userope tracker 1`, ... are added with the workflow of the first one).
* The issues that start in the first six days are closed on their due date, with 16 hours spent
  on that day. No done ratio is set. The EVM setting is made (the holidays are not left out); a
  baseline is not.
* `create_full` makes another project, `evm-userope-full`, anew: the same data, with every case
  to check in it. The added issues have subjects that say what they are for.
  * An issue without a start date, 8 hours of its own on `Parent 1`, issues over their estimate
    (one closed, one open) and overdue issues (one in progress, one not started).
  * Every other open issue that has started is in progress, with a done ratio (25, 50 or 75 %)
    and the hours of it.
  * A baseline, and changes after it: one issue with another due date and estimate, one without
    its start date and one added.
  * One version and one subject too long for the lists.
  * Users `evm-userope-user-tab` (the EVM tab only), `-view` (also sees the baselines and the
    reports) and `-noevm` (member without EVM permissions), with the roles `Userope role ...`,
    and `-outsider` (not a member). Their password is printed (`PASSWORD=...` sets it).
  * A user or a role of these names that is already there is used again: **its password and its
    permissions are overwritten**. Run it on a development database only.
* `cleanup` deletes both projects, their users and the added trackers and roles.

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
