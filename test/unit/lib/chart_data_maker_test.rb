require File.expand_path("evm_calculation_test_helper", __dir__)

# Unit tests for ChartDataMaker (lib/chart_data_maker.rb).
#
# Called as ChartDataMaker.evm_chart_data(evm) /
# ChartDataMaker.performance_chart_data(evm) (see EvmsController and
# EvmBreakdownController), with a real CalculateEvm built the same way
# CalculateEvmTest builds one. The comments of each test derive the expected
# values by hand. No day is left out (exclude_holiday is off), and a date
# "1/2" below is 2026-01-02.
class ChartDataMakerTest < ActiveSupport::TestCase
  include EvmCalculationBuilder

  def test_evm_chart_data_for_a_finished_project_has_no_forecast_series
    # Same fixture as CalculateEvmTest: closes on day 4, basis date day 10 ->
    # already finished, so CalculateEvm forces forecast off regardless of
    # the :forecast option, and the forecast series stay empty.
    issue = FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 5), 10.0, 100,
                          Time.utc(2026, 1, 4, 3, 0, 0), false,
                          [FakeJournal.new(Time.utc(2026, 1, 2, 1, 0, 0), 60)])
    costs = { Date.new(2026, 1, 2) => 5.0, Date.new(2026, 1, 4) => 3.0 }
    evm = build_evm([issue], Date.new(2026, 1, 10), costs)

    chart = ChartDataMaker.evm_chart_data(evm)

    assert_equal %i[labels pv_actual pv_daily pv_baseline ac ev bac eac eac_daily ac_forecast ev_forecast],
                 chart.keys
    assert_equal 6, chart[:labels].length
    assert_equal %w[2026-01-01 2026-01-06], [chart[:labels].first, chart[:labels].last]
    # PV: 10h over 1/1-1/5 = 2h a day, nothing on 1/6 (the day after the end)
    assert_equal "[2.0,4.0,6.0,8.0,10.0,null]", chart[:pv_actual].to_json
    # EV: 60% of 10h on 1/2, the rest on the close (1/4). AC: 5h, then 5 + 3
    assert_equal "[null,6.0,null,10.0,null,null]", chart[:ev].to_json
    assert_equal "[null,5.0,null,8.0,null,null]", chart[:ac].to_json
    # finished_date present -> CalculateEvm#initialize forces @forecast = false,
    # so evm_chart_data's `if evm.forecast` branch never runs and these stay empty.
    assert_equal "[]", chart[:bac].to_json
    assert_equal "[]", chart[:eac].to_json
  end

  def test_evm_chart_data_for_an_unfinished_project_with_forecast_on_fills_the_forecast_series
    # Not finished (done_ratio 40, no closed_on) and basis date is before the
    # due date, so the `if evm.forecast` branch in evm_chart_data actually runs.
    issue = FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 5), 10.0, 40,
                          nil, false, [FakeJournal.new(Time.utc(2026, 1, 2, 1, 0, 0), 40)])
    costs = { Date.new(2026, 1, 2) => 3.0 }
    evm = build_evm([issue], Date.new(2026, 1, 3), costs)
    assert evm.forecast, "fixture should keep forecast on (project not finished)"

    chart = ChartDataMaker.evm_chart_data(evm)

    # basis 1/3: PV 6, EV 4 (40% of 10h), AC 3. BAC 10
    # EAC = AC + (BAC - EV) / CPI = 3 + 6 / 1.33 = 7.5
    # ES = 2 (PV is 4 on 1/2), AT = 3, TEAC = SAC 5 * 3 / 2 = 7.5, rounded to 8 days:
    # the forecast lines end on 1/8, and the chart on 1/9
    assert_equal "[10.0,null,null,null,null,null,null,null,10.0]", chart[:bac].to_json
    assert_equal "[7.5,null,null,null,null,null,null,null,7.5]", chart[:eac].to_json
    assert_equal "[null,null,3.0,null,null,null,null,7.5,null]", chart[:ac_forecast].to_json
    assert_equal "[null,null,4.0,null,null,null,null,10.0,null]", chart[:ev_forecast].to_json
  end

  def test_performance_chart_data_returns_spi_cpi_cr_series
    issue = FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 5), 10.0, 100,
                          Time.utc(2026, 1, 4, 3, 0, 0), false,
                          [FakeJournal.new(Time.utc(2026, 1, 2, 1, 0, 0), 60)])
    costs = { Date.new(2026, 1, 2) => 5.0, Date.new(2026, 1, 4) => 3.0 }
    evm = build_evm([issue], Date.new(2026, 1, 10), costs, forecast: false)

    perf = ChartDataMaker.performance_chart_data(evm)

    assert_equal %i[labels spi cpi cr], perf.keys
    # the chart ends on the finished date (Jan 4), not on the day after the due date
    assert_equal 4, perf[:labels].length
    # 1/2, 1/3, 1/4: EV 6, 8, 10 and AC 5, 6.5, 8 (1/3 is halfway), PV 4, 6, 8
    # SPI = EV / PV, CPI = EV / AC, CR = SPI * CPI (before rounding)
    assert_equal "[null,1.5,1.33,1.25]", perf[:spi].to_json
    assert_equal "[null,1.2,1.23,1.25]", perf[:cpi].to_json
    assert_equal "[null,1.8,1.64,1.56]", perf[:cr].to_json
  end

  # ---- more scenarios (added before splitting evm_chart_data & co. into
  # smaller methods, to pin their behavior down). The expected series were
  # produced by running the code *before* that split; the hand-checkable
  # parts are noted in the comments.

  def test_evm_chart_data_with_a_baseline_adds_the_baseline_series_and_extends_the_chart
    # baseline: 20h over Jan 1-10 (2h/day); actual plan: 10h over Jan 1-5
    baseline = [FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 10), 20.0, 0)]
    issue = FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 5), 10.0, 40, nil, false,
                          [FakeJournal.new(Time.utc(2026, 1, 2, 1, 0, 0), 40)])
    costs = { Date.new(2026, 1, 2) => 6.0, Date.new(2026, 1, 3) => 2.0 }
    evm = build_evm([issue], Date.new(2026, 1, 3), costs, baselines: baseline)

    chart = ChartDataMaker.evm_chart_data(evm)

    # chart runs to the day after the baseline's due date (Jan 11): 11 days
    assert_equal 11, chart[:labels].length
    assert_equal "[2.0,4.0,6.0,8.0,10.0,12.0,14.0,16.0,18.0,20.0,null]", chart[:pv_baseline].to_json
    assert_equal "[2.0,4.0,6.0,8.0,10.0,null,null,null,null,null,null]", chart[:pv_actual].to_json
    assert_equal "[null,6.0,8.0,null,null,null,null,null,null,null,null]", chart[:ac].to_json
    assert_equal "[null,8.0,8.0,null,null,null,null,null,null,null,null]", chart[:ev].to_json
    # BAC is the baseline's (20h), and EV is 40% of it
    # daily EAC = AC + (BAC - EV) / CPI: on 1/2, 6 + 12 / (8 / 6) = 15 (CPI is not
    # rounded, as in EAC); on 1/3, 8 + 12 / 1 = 20
    assert_equal "[20.0,null,null,null,null,null,null,null,null,null,20.0]", chart[:bac].to_json
    assert_equal "[null,15.0,20.0,null,null,null,null,null,null,null,null]", chart[:eac_daily].to_json
  end

  def test_evm_chart_data_for_an_overdue_project_forecasts_beyond_the_due_date
    issue = FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 5), 10.0, 40, nil, false,
                          [FakeJournal.new(Time.utc(2026, 1, 2, 1, 0, 0), 40)])
    costs = { Date.new(2026, 1, 2) => 6.0, Date.new(2026, 1, 3) => 2.0 }
    evm = build_evm([issue], Date.new(2026, 1, 10), costs)

    chart = ChartDataMaker.evm_chart_data(evm)

    # basis 1/10: EV 4, AC 8, so CPI 0.5 and EAC = 8 + 6 / 0.5 = 20
    # ES = 2, AT = 10, TPI = 0.2, TEAC = SAC 5 / 0.2 = 25 days
    # forecast finish is Jan 25, so the chart runs to Jan 26
    assert_equal 26, chart[:labels].length
    assert_equal "[]", chart[:pv_baseline].to_json
    assert_equal "[null,null,null,null,null,null,null,null,null,8.0,null,null,null," \
                 "null,null,null,null,null,null,null,null,null,null,null,20.0,null]", chart[:ac_forecast].to_json
    assert_equal "[null,null,null,null,null,null,null,null,null,4.0,null,null,null," \
                 "null,null,null,null,null,null,null,null,null,null,null,10.0,null]", chart[:ev_forecast].to_json
  end

  def test_performance_chart_data_fills_the_days_between_dates_with_values
    # EV/AC only change on Jan 2, 9 and 15; the indicators of the days in
    # between are computed from values interpolated on a straight line.
    issue = FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 20), 40.0, 70, nil, false,
                          [FakeJournal.new(Time.utc(2026, 1, 2, 1, 0, 0), 20),
                           FakeJournal.new(Time.utc(2026, 1, 9, 1, 0, 0), 50),
                           FakeJournal.new(Time.utc(2026, 1, 15, 1, 0, 0), 70)])
    costs = { Date.new(2026, 1, 2) => 4.0, Date.new(2026, 1, 9) => 9.0, Date.new(2026, 1, 15) => 5.0 }
    evm = build_evm([issue], Date.new(2026, 1, 16), costs)

    perf = ChartDataMaker.performance_chart_data(evm)
    chart = ChartDataMaker.evm_chart_data(evm)

    # the performance chart ends on the basis date (Jan 16), the EVM chart runs to the end of the plan
    assert_equal 16, perf[:labels].length
    assert_equal "2026-01-16", perf[:labels].last
    # PV is 2h a day. EV is 8, 20, 28 on 1/2, 1/9, 1/15 and AC is 4, 13, 18,
    # on a straight line between them; on 1/16 both stay as on 1/15.
    # e.g. 1/3: EV = 8 + 12/7 = 9.71, AC = 4 + 9/7 = 5.29, PV 6: SPI 1.62, CPI 1.84
    #      1/16: EV 28, AC 18, PV 32: SPI 0.88, CPI 1.56
    assert_equal "[null,2.0,1.62,1.43,1.31,1.24,1.18,1.14,1.11,1.07,1.03,1.0,0.97,0.95,0.93,0.88]",
                 perf[:spi].to_json
    assert_equal "[null,2.0,1.84,1.74,1.67,1.63,1.59,1.56,1.54,1.54,1.55,1.55,1.55,1.55,1.56,1.56]",
                 perf[:cpi].to_json
    # EV: 20% / 50% / 70% of 40h
    assert_equal "[null,8.0,null,null,null,null,null,null,20.0,null,null,null," \
                 "null,null,28.0,28.0,null,null,null,null,null,null,null,null]",
                 chart[:ev].to_json
  end

  def test_performance_chart_ends_on_the_basis_date_even_when_the_forecast_runs_far_after_it
    issue = FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 20), 40.0, 10, nil, false,
                          [FakeJournal.new(Time.utc(2026, 1, 2, 1, 0, 0), 10)])
    evm = build_evm([issue], Date.new(2026, 1, 8), { Date.new(2026, 1, 2) => 8.0 })

    assert_operator ChartDataMaker.evm_chart_data(evm)[:labels].last, :>, "2026-01-20"
    assert_equal "2026-01-08", ChartDataMaker.performance_chart_data(evm)[:labels].last
  end

  # BAC 100.04h, EV 10h, AC 78h: CPI is 0.128... (shown as 0.13)
  # EAC = 78 + 90.04 * 78 / 10 = 780.312. With the rounded CPI it would be 770.62
  def test_the_daily_eac_of_the_basis_date_is_eac_before_the_ratio_is_rounded
    basis_date = Date.new(2026, 1, 5)
    issues = [january_issue(10.0, ratio: 100, closed_on: Time.utc(2026, 1, 5, 3)), january_issue(90.04)]
    evm = build_evm(issues, basis_date, { basis_date => 78.0 })

    daily = ChartDataMaker.evm_chart_data(evm)[:eac_daily].compact

    assert_equal 0.13, evm.today_cpi
    assert_equal [780.31, 780.3], [daily.first, evm.eac]
  end

  def test_eac_daily_axis_max_is_nil_when_the_daily_eac_stays_within_the_limit
    chart = { labels: %w[a b], pv_actual: [10.0, 100.0], ev: [1.0, 50.0], bac: [100.0, 100.0],
              eac_daily: [150.0, 120.0] }

    assert_nil ChartDataMaker.eac_daily_axis_max(chart)
  end

  def test_eac_daily_axis_max_is_one_and_a_half_times_the_largest_other_value_rounded_up
    chart = { labels: %w[a b], pv_actual: [10.0, 19_307.0], bac: [19_307.0, 19_307.0], eac: [nil, 11_646.4],
              eac_daily: [137_907.14, 15_000.0] }

    # 19307 * 1.5 = 28960.5 -> 29000
    assert_equal 29_000, ChartDataMaker.eac_daily_axis_max(chart)
  end

  def test_eac_daily_axis_max_is_nil_without_values
    assert_nil ChartDataMaker.eac_daily_axis_max(labels: [], pv_actual: [], eac_daily: [])
    assert_nil ChartDataMaker.eac_daily_axis_max(labels: %w[a], pv_actual: [0.0], eac_daily: [5.0])
  end

  # A day on which only the spent time grew has its own point: 40 + (10 - 5) / (5 / 40)
  def test_the_daily_eac_has_a_point_on_a_day_of_spent_time_only
    evm = build_evm([january_issue(10, ratio: 50)], Date.new(2026, 1, 9),
                    { Date.new(2026, 1, 5) => 5.0, Date.new(2026, 1, 7) => 35.0 })

    assert_equal [10.0, 80.0], ChartDataMaker.evm_chart_data(evm)[:eac_daily].compact.first(2)
  end
end
