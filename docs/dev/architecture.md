# Architecture

How the plugin is built: where it plugs into Redmine, how the EVM values are calculated, and the
tables it adds. For how to use the plugin, see the [User Guide](../en/index.md); for the meaning of
each value, see [Reading EVM](../en/evm-basics.md).

[日本語](architecture_ja.md)

* [1. Overview](#1-overview)
* [2. Where the plugin plugs into Redmine](#2-where-the-plugin-plugs-into-redmine)
* [3. Folders](#3-folders)
* [4. The EVM calculation](#4-the-evm-calculation)
* [5. Pages and controllers](#5-pages-and-controllers)
* [6. Data model](#6-data-model)
* [7. Where to make a change](#7-where-to-make-a-change)

## 1. Overview

The plugin calculates EVM (earned value management) from what a Redmine project already has:
the **start date, due date and estimated time** of the issues (or the due date of their version),
the **changes of the done ratio** in the journals, the **date an issue was closed**, and the
**spent time**. It needs no custom field and no other input, so the same calculation works for any
Redmine project. The unit of every value is the hour.

```mermaid
flowchart LR
  subgraph Redmine["Redmine data (read only)"]
    I["issues"] --- J["journals: done ratio"]
    I --- T["time entries"]
    I --- V["versions"]
  end
  subgraph Plugin["Plugin tables"]
    S["evmsettings"]
    B["evmbaselines / evmbaseline_issues"]
    R["project_evmreports"]
  end
  Redmine --> C["EVM calculation<br/>lib/"]
  S --> C
  B --> C
  C --> P["pages, charts, CSV, REST API"]
  P -->|save| B
  P -->|save| R
```

## 2. Where the plugin plugs into Redmine

Everything is registered in `init.rb`.

| What | How |
| --- | --- |
| Project module `Issuevm` | `project_module :Issuevm`. The pages work only in projects where the module is on. |
| Permissions | `view_evms` (the EVM pages; members only), `manage_evmbaselines`, `view_evmbaselines`, `manage_evmsettings`, `view_project_evmreports`, `manage_project_evmreports`. The three `view_` ones are `read: true` (they work in closed projects too). |
| Project menu | The EVM tab (`menu :project_menu, :issuevm`), to `EvmsController#index`. |
| Activity and search | `Redmine::Activity.register` and `Redmine::Search.available_search_types` for baselines and reports (`acts_as_event`, `acts_as_activity_provider`, `acts_as_searchable` in the models). |
| Attached files | `EvmAttachable` (`acts_as_attachable`) in the baseline and report models, registered for the attachment pages of Redmine with `attachment_object_type` in `init.rb`. The preview is `EvmAttachmentPreview`. |
| Project deletion | `Project.include EvmProjectPatch`: deletes the plugin's records with the project. |
| View hook | `EvmHookViewListener`: adds the style sheet to every page and the EVM box to the overview page of a project (`view_projects_show_left`). |
| Routes | `config/routes.rb`: one resource per page under `projects/:project_id/`, with routes only for the actions the page has (`only:`). |
| Gems | `holidays` (public holidays of a region), in `Gemfile`. |

## 3. Folders

| Folder | What is in it |
| --- | --- |
| `app/controllers` | One controller per page. `BaseevmController` is the parent of all of them. |
| `app/helpers` | View helpers: cards, judgement of the indicators, tables, links. |
| `app/models` | The four models of the plugin's tables (see [6](#6-data-model)). |
| `app/views` | ERB views; `evms/index.api.rsb` is the REST API. |
| `lib/` | **The EVM calculation** and the reading of the data. Loaded by Zeitwerk (file name = constant name). |
| `lib/tasks` | Rake tasks: cleanup of records of deleted projects, benchmark. |
| `assets/` | JavaScript (charts drawn with Redmine's Chart.js, as a Stimulus controller), CSS, icons. |
| `config/locales` | Six languages (`en.yml` is the reference). |
| `db/migrate` | Migrations of the plugin's tables. |
| `test/` | `unit`, `functional`, `integration`. See [Testing](testing.md). |
| `tools/` | Benchmark and screenshots, run by hand ([tools/README.md](../../tools/README.md)). |

## 4. The EVM calculation

This is the core of the plugin. Its structure has stayed the same since the first versions:
**each of PV, EV and AC is a hash of "date => value of that day", turned into a running total by
date**. Every indicator is then read from the running totals on the basis date.

### 4.1 Flow of a request

```mermaid
flowchart TD
  A["Controller<br/>BaseevmController#find_common_setting"] -->|Evmsetting| B["EvmSettingParamBuilder<br/>cfg_param: basis_date, etc_method,<br/>working_hours, exclude_holiday, region, ..."]
  A --> D["IssueDataFetcher<br/>evm_issues, evm_costs"]
  A --> E["BaselineDataFetcher<br/>project_baseline"]
  B --> F
  D --> F
  E --> F
  F["CalculateEvmLogic::CalculateEvm.new<br/>baselines, issues, costs, options"]
  F --> PV1["CalculatePv<br/>actual issues"]
  F --> PV2["CalculatePv<br/>baseline issues, when selected"]
  F --> EV["CalculateEv"]
  F --> AC["CalculateAc"]
  F --> IND["PerformanceIndicators<br/>CompletionForecast"]
  IND --> CH["ChartDataMaker"]
  IND --> OUT["views / CSV / REST API"]
  CH --> OUT
```

* `ProjectEvmBuilder#build_project_evm` builds the `CalculateEvm` of a project. The main page
  (`EvmsController`) and the overview box (`EvmHookViewListener`) both use it, so they show the same
  numbers.
* The breakdown pages (`EvmBreakdownController` and its four subclasses) build one `CalculateEvm`
  per version, assignee, parent issue or tracker, from the issues of that item and, with a baseline,
  the plan of those issues in the baseline (an empty list when the baseline plans none of them).

### 4.2 The classes

| Class / module | File | Role |
| --- | --- | --- |
| `BaseCalculateEvm` | `lib/base_calculate_evm.rb` | Base of PV, EV and AC: `daily` (date => value), `cumulative` (running total by date), `cumulative_at`, `today_value` (the value on the basis date). |
| `CalculatePv` | `lib/calculate_pv.rb` | PV: the estimated time of each issue spread evenly over its working days (start date to due date; without a due date, the due date of its version). Also BAC, SAC, the state of the plan on the basis date and AT. |
| `EvmEarnedSchedule` | `lib/evm_earned_schedule.rb` | ES, read from the cumulative PV, with the part of a day interpolated. Mixed into `CalculatePv`. |
| `EvmPlanPeriod` | `lib/evm_plan_period.rb` | The issues the plan is made of (those with estimated hours above 0, or all of them when there is none) and its start and due date. Mixed into `CalculatePv` and `EvmPlanSummary`. |
| `EvmPlanSummary` | `lib/evm_plan_summary.rb` | The start date, the due date and the BAC of the plan without spreading the PV over the days (the page of a new baseline). |
| `CalculateEv` | `lib/calculate_ev.rb` | EV: on each change of the done ratio, estimated time × the change; a closed issue reaches 100% on the date it was closed. |
| `EvIssueReader` | `lib/ev_issue_reader.rb` | Reads the done ratio journals of all the issues in one query. |
| `EvDoneRatios` | `lib/ev_done_ratios.rb` | The done ratio of an issue on each date: the one it was created with and the changes of it. Mixed into `CalculateEv`. |
| `CalculateAc` | `lib/calculate_ac.rb` | AC: spent time by date. |
| `CalculateEvmLogic::CalculateEvm` | `lib/calculate_evm_logic.rb` | Puts PV (baseline or actual), EV and AC together: BAC, complete ratio, finished date. |
| `PerformanceIndicators` | `lib/calculate_evm_logic/performance_indicators.rb` | SPI, CPI, CR, TCPI, ES, AT, TV, TPI. |
| `CompletionForecast` | `lib/calculate_evm_logic/completion_forecast.rb` | ETC (by the ETC method), EAC, VAC, TEAC, TVAC, forecast finish date. |
| `CsvExport` | `lib/calculate_evm_logic/csv_export.rb` | PV, EV and AC of each date as CSV. |
| `EvmWorkingDays` | `lib/evm_working_days.rb` | Working days: Redmine's non-working days of the week and the public holidays of the region (`holidays` gem), when the setting leaves holidays out. |
| `EvmDayEnd` | `lib/evm_day_end.rb` | The last moment of the basis date, in the time zone of the user: the closed issues and the changes of an issue are counted until it. |
| `EvmHoursPrecision` | `lib/evm_hours_precision.rb` | The rounding of hours (to 6 decimals) before they are compared, which leaves out only the error of adding decimal fractions. |
| `ChartDataMaker` | `lib/chart_data_maker.rb` (+ `chart_data_maker/`) | Series of the EVM chart and the performance chart (pure functions of a `CalculateEvm`). |
| `IssueDataFetcher` | `lib/issue_data_fetcher.rb` (+ `issue_data_fetcher/`) | The queries: target issues, spent time, lists for the breakdowns, counts, baseline differences. |
| `BaselineDataFetcher` | `lib/baseline_data_fetcher.rb` | The issues of a baseline, the selectable baselines. |
| `EvmSettingParamBuilder` | `lib/evm_setting_param_builder.rb` | `Evmsetting` → options of the calculation and of the display (`cfg_param`). |
| `EvmBaselineVariance` | `lib/evm_baseline_variance.rb` | How much BAC, the due date and the schedule moved from the baseline. |
| `EvmHiddenRisks` | `lib/evm_hidden_risks.rb` | Delays and overruns of single issues that the totals of SV and CV can hide. |
| `EvmHiddenRisks::IssuePlans`, `StatusHistory` | `lib/evm_hidden_risks/` | The plan they are judged with (the baseline or the issues now), and the status at the basis date (from the history). |
| `EvmBaselinePlans` | `lib/evm_baseline_plans.rb` | The baseline plan of each issue, which the pages with a list compare with. |
| `EvmVersionDueDates` | `lib/evm_version_due_dates.rb` | The due date of the target version, for the issues without a due date (one query). |
| `EvmSpentHours` | `lib/evm_spent_hours.rb` | The spent time of each issue until the basis date (one query). |
| `EvmIssueListValues` | `lib/evm_issue_list_values.rb` | EV, AC and baseline plan of each issue, for the issue lists. |
| `EvmOrphanRecords` | `lib/evm_orphan_records.rb` | The records left behind by projects deleted before `EvmProjectPatch`, which the rake tasks of `orphans` count and delete. |

### 4.3 Rules worth knowing

* **Target issues**: issues of the project and its subprojects that have a start date, and a due
  date or a version with a due date (`IssueDataFetcher#evm_target_condition`). The others are listed
  on the "excluded issues" page.
* **Hours and days**: every value is calculated in hours. Methods with a `hours` argument divide by
  it, so passing the basis hours of a day (`working_hours`) gives days.
* **Baseline**: when a baseline is used, the PV and BAC come from the baseline issues
  (`evmbaseline_issues`). EV and AC count the issues of the baseline that are still in the
  project (or its subprojects), with or without a start date and a due date now, and EV uses the
  estimated time of the baseline. A project
  that has baselines always uses one (the selected one, or the latest).
* **Parent issues**: a parent's own estimated time is counted in BAC and PV like any issue, but the
  estimated time of its descendants is not in its EV (they earn it; since 7.0.4). Its own estimated
  time is earned by its own done ratio (when the setting calculates the done ratio from the
  subtasks, the parent has no history of it, so it earns nothing until it is closed). Estimated time should be on the
  leaf issues; the main page warns about parents that hold it.
* **Basis date**: everything is judged on the basis date (today by default, or the date given on the
  page), in the time zone of the user.

## 5. Pages and controllers

| Controller | Page | Permission |
| --- | --- | --- |
| `EvmsController` | Main page (also CSV and REST API) | `view_evms` |
| `EvmversionsController`, `EvmassigneesController`, `EvmparentissuesController`, `EvmtrackersController` (`EvmBreakdownController`) | Breakdown by version, assignee, parent issue, tracker | `view_evms` |
| `EvmincompletesController`, `EvmoverrunsController` (`EvmRiskIssuesController`) | Issues not started or not finished; issues over their estimate | `view_evms` |
| `EvmexcludesController` | Issues excluded from the calculation | `view_evms` |
| `EvmparenthoursController` | Parent issues that hold estimated time | `view_evms` |
| `EvmbaselinediffdetailsController` | Differences from the baseline | `view_evms` |
| `EvmbaselinesController` | Baselines (list, new, show, edit) | `view_evmbaselines`, `manage_evmbaselines` |
| `EvmreportsController` | Project reports | `view_project_evmreports`, `manage_project_evmreports` |
| `EvmsettingsController` | Common setting of the project | `manage_evmsettings` |

`BaseevmController` finds the project and reads the common setting (`@evm_setting`, `@cfg_param`)
for all of them. The pages pass `back_url` to each other so that "Back" returns to the page a page
was opened from (`EvmBackUrl`).

## 6. Data model

The plugin adds four tables. They have **no foreign key constraints**; the relations are those of
the models, and the records are deleted by Rails (`dependent:`).

```mermaid
erDiagram
  projects ||--o| evmsettings : "common setting"
  projects ||--o{ evmbaselines : "baselines"
  projects ||--o{ project_evmreports : "reports"
  evmbaselines ||--o{ evmbaseline_issues : "copy of the plan"
  issues ||..o{ evmbaseline_issues : "issue_id (id only)"
  evmbaselines |o..o{ project_evmreports : "baseline_id (id only)"
  users ||..o{ evmbaselines : "author_id"
  users ||..o{ project_evmreports : "author_id, update_user_id"
  users ||..o{ evmsettings : "user_id (last updated by)"
```

A solid line is a relation declared in the models; a dotted line is an id the table only stores.

### evmsettings: the common setting of a project

One record per project (read with `Evmsetting.find_by(project_id:)`; a validation of the model and
the unique index on `project_id` of migration 012 keep it so). The EVM pages need it: without it, the main page goes to the setting page.

| Column | Meaning |
| --- | --- |
| `project_id` | The project. |
| `basis_hours` | Hours of a working day (used to show days). |
| `etc_method` | ETC method: `method1` (BAC − EV), `method2` (÷ CPI), `method3` (÷ CR). |
| `view_forecast` | Show the forecast lines on the EVM chart. |
| `exclude_holidays`, `region` | Leave out non-working days and the public holidays of the region. |
| `threshold_spi`, `threshold_cpi`, `threshold_cr`, `threshold_sv`, `threshold_cv` | "Late" thresholds (SV and CV in hours, 0 or less; empty SV/CV use the defaults of the model). |
| `caution_sv`, `caution_cv`, `caution_spi`, `caution_cpi`, `caution_cr` | "Caution" thresholds (empty uses the defaults of the model). |
| `color_scheme` | `standard`, `colorblind` or `mono`. |
| `display_unit` | `hour` or `day`. |
| `user_id`, `created_on`, `updated_on` | Who saved it last, and when. |

### evmbaselines: a baseline (a saved plan)

| Column | Meaning |
| --- | --- |
| `project_id` | The project. |
| `subject`, `description` | Name and description. |
| `based_on` | The date the plan was saved for. |
| `author_id`, `created_on`, `updated_on` | Who made it, and when. |

### evmbaseline_issues: the issues of a baseline

A copy of the plan of each issue when the baseline was made. The PV and BAC of a baseline are
calculated from these rows.

| Column | Meaning |
| --- | --- |
| `evmbaseline_id` | The baseline. |
| `issue_id` | The issue it was copied from. |
| `start_date`, `due_date`, `estimated_hours` | The plan at that time. |
| `leaf` | Whether the issue had no children at that time. |

### project_evmreports: a project report

| Column | Meaning |
| --- | --- |
| `project_id`, `status_date` | The project and the date the report is about. |
| `report_text` | The text of the report. |
| `baseline_id` | The baseline used for the values. |
| `evm_bac`, `evm_pv`, `evm_ev`, `evm_ac`, `evm_sv`, `evm_cv` | The values on `status_date`, saved with the report, in the unit of `evm_unit`. |
| `evm_unit` | `hour` or `day`: the `display_unit` of the setting when the report was created. The reports of 7.0.6 or earlier are in days. |
| `author_id`, `update_user_id`, `created_on`, `updated_on` | Who wrote and who last changed it. |

### When a record is deleted

| Deleted | What happens |
| --- | --- |
| A project | Its setting, baselines (with their issues) and reports are deleted, with their attached files (`EvmProjectPatch`). Records left by projects deleted before this patch can be counted and deleted with `rake redmine_issue_evm:orphans:count` / `:delete` (`lib/tasks/redmine_issue_evm.rake`). |
| A report | Its attached files are deleted, also when a new report of the same status date replaces it. |
| A baseline | Its `evmbaseline_issues` and attached files are deleted. A report that used it keeps the `baseline_id`, which then points to nothing (the page shows no baseline). |
| An issue | Its rows in `evmbaseline_issues` stay: a baseline is a copy of the plan of that time. |
| A user | The ids stay in the plugin's tables. |

## 7. Where to make a change

| To ... | Look at |
| --- | --- |
| add or change an indicator | `lib/calculate_evm_logic/performance_indicators.rb` or `completion_forecast.rb`, the views `evms/_measure_evm.erb` / `_measure_es.erb`, the REST API `evms/index.api.rsb`, the explanation keys `explanation_*` of every language file, and [Reading EVM](../en/evm-basics.md). |
| change which issues are counted | `IssueDataFetcher#evm_target_condition` (all the pages use it). |
| change how a day is counted | `EvmWorkingDays`. |
| add a breakdown page | a subclass of `EvmBreakdownController` (implement `breakdown_param`, `selectable_options`, `evm_inputs_for`), a route, a permission in `init.rb`. |
| change a chart | `ChartDataMaker` (the data) and `assets/javascripts/evm_chart_controller.js` (the drawing). |
| add a setting | a migration (see [CONTRIBUTING](../../CONTRIBUTING.md#database-migrations)), `Evmsetting`, `EvmsettingsController::PERMITTED_ATTRIBUTES`, `EvmSettingParamBuilder`. |
