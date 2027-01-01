# AGENTS.md

Instructions for AI coding agents that work on redmine_issue_evm, an EVM plugin for Redmine 7.
Read [CONTRIBUTING.md](CONTRIBUTING.md) first: branches, tests, RuboCop, translations and pull
requests are described there and are not repeated here.

## How to work

* Before you implement a change of EVM values or judgements, a database migration, the REST API,
  a setting or a permission, show the options, an example of the values that change and your
  recommendation, and let the person who asked decide.
* One theme for one change. Report what you notice outside the request instead of fixing it.
* Say "not run" for a test or a check you have not run.

## Numbers

* Calculate with the values as they are, and round once, the value that is shown or given out.
* A value or a judgement must not depend on the unit (hours or days). Judge SV and CV in hours.
* A value that cannot be calculated is `nil` ("-" on the pages, null in the REST API), not 0.
  The completion rate is the exception: it is 0.0 when BAC is 0.
* Hours and days have one decimal; those of the charts, the CSV and each issue in the lists have
  two. SPI, CPI, CR, TCPI and TPI have two.
* A Float divided by zero does not raise. Check the divisor first (`no_hours?` for hours).
  `round` and `round(0)` raise `FloatDomainError` for `NaN` and `Infinity`; `round(1)` and more
  return them as they are.
* Sums of hours are not exact: compare them with `comparable_hours`. Do not show `-0.0`.

## Pages

* The same value has the same decimals and the same judgement on every page: use
  `evm_judged_cell`, `evm_ratio`, `evm_hours_and_days` and `evm_page_class`.

## Redmine and Rails

* Look up an id from a parameter within the project (`project_id: @project.id`), or check that it
  is one of the choices the page offers.
* Something that is not found is a 404 or an empty state, never a 500.
* Take the attributes of a form with `params.expect`. A single value can be read with
  `params[:key]`, and must be checked.

## JavaScript

* After asynchronous work, check `this.element.isConnected`.
* Clean up in `disconnect()`.

## Design and tests

* Calculation is in `lib/`, the making of the HTML in `app/helpers/`. A controller checks the
  permission and that the records exist, and calls them.
* A new or changed calculation has tests of the limits: PV, AC, EV or BAC of 0, a start date
  equal to the due date, a period without a working day, and the id of a deleted record or of
  another project.
* A period without a working day counts all its days as working days. Do not change this
  without asking.
