require File.expand_path("evm_calculation_test_helper", __dir__)

# The cases in which a divisor of an EVM value is 0: no error, and no
# "Infinity" or "NaN" (the value is nil, or the forecast line is not drawn).
class CalculateEvmZeroDivisionTest < ActiveSupport::TestCase
  include EvmCalculationBuilder

  # one open issue, Jan 5-9 2026
  def open_issue(hours, start_date = Date.new(2026, 1, 5), due_date = Date.new(2026, 1, 9))
    FakeIssue.new(start_date, due_date, hours, 0, nil, false, [])
  end

  def closed_issue(hours, closed_on, start_date = Date.new(2026, 1, 5), due_date = Date.new(2026, 1, 9))
    FakeIssue.new(start_date, due_date, hours, 100, closed_on.in_time_zone + 3.hours, false, [])
  end

  def build(issues, basis_date, costs = {}, etc_method: "method2")
    build_evm(issues, basis_date, costs, etc_method: etc_method)
  end

  def assert_no_forecast_lines(evm)
    assert_nil evm.forecast_finish_date
    data = ChartDataMaker.evm_chart_data(evm)
    assert data[:ac_forecast].compact.empty?
    assert data[:ev_forecast].compact.empty?
    assert data[:eac].compact.any?, "the EAC line stays"
  end

  # The dates of the chart that have a daily EAC
  def eac_daily_labels(evm)
    data = ChartDataMaker.evm_chart_data(evm)
    data[:labels].zip(data[:eac_daily]).filter_map { |label, value| label if value }
  end

  # EV 0.5h of PV 500.5h: SPI rounds to 0.00
  def tiny_progress_issues
    [open_issue(500), closed_issue(0.5, Date.new(2026, 1, 6))]
  end

  def test_no_forecast_finish_date_when_spi_rounds_to_zero
    evm = build(tiny_progress_issues, Date.new(2026, 1, 9), { Date.new(2026, 1, 6) => 1.0 })

    assert_equal 0.0, evm.today_spi
    assert_equal 0.5, evm.today_ev
    assert_no_forecast_lines(evm)
  end

  def test_no_forecast_finish_date_when_spi_rounds_to_zero_after_the_due_date
    assert_no_forecast_lines(build(tiny_progress_issues, Date.new(2026, 1, 20), { Date.new(2026, 1, 6) => 1.0 }))
  end

  # EV 8h of BAC 16h, before anything is planned
  def early_work_issues
    later = [Date.new(2026, 2, 2), Date.new(2026, 2, 6)]
    [open_issue(nil), closed_issue(8, Date.new(2026, 1, 6), *later), open_issue(8, *later)]
  end

  # the issue without hours does not move the start of the plan (02-02), so the
  # basis date is before it: the forecast finish date is the due date
  def test_spi_and_cr_are_nil_when_there_is_ev_before_the_plan_starts
    evm = build(early_work_issues, Date.new(2026, 1, 7), { Date.new(2026, 1, 6) => 4.0 })

    assert_equal [0.0, 8.0], [evm.today_pv, evm.today_ev]
    assert_equal [nil, 2.0, nil], [evm.today_spi, evm.today_cpi, evm.today_cr]
    assert_equal [nil, 2.0, nil], [evm.today_spi(8), evm.today_cpi(8), evm.today_cr(8)]
    assert_equal Date.new(2026, 2, 6), evm.forecast_finish_date
  end

  # Only the pessimistic method divides by CR
  def test_etc_without_cr_is_nil_only_for_the_method_that_divides_by_it
    results = %w[method1 method2 method3].map do |method|
      build(early_work_issues, Date.new(2026, 1, 7), { Date.new(2026, 1, 6) => 4.0 }, etc_method: method).etc
    end

    assert_equal [8.0, 4.0, nil], results
  end

  def test_cpi_and_cr_are_nil_without_spent_time_and_there_is_no_eac_to_draw
    evm = build([open_issue(8), closed_issue(8, Date.new(2026, 1, 6))], Date.new(2026, 1, 7))
    data = ChartDataMaker.evm_chart_data(evm)

    assert_equal [nil, nil], [evm.today_cpi, evm.today_cr]
    assert evm.today_spi.positive?
    assert_empty data[:eac].compact
    assert_empty data[:ac_forecast].compact
    assert_not_empty data[:ev_forecast].compact
  end

  def test_the_ratios_are_zero_when_only_ev_is_zero
    evm = build([open_issue(8)], Date.new(2026, 1, 7), { Date.new(2026, 1, 6) => 4.0 })

    assert_equal [0.0, 0.0, 0.0], [evm.today_spi, evm.today_cpi, evm.today_cr]
  end

  def test_daily_eac_has_no_value_on_the_days_without_ev_and_ac
    issues = [closed_issue(nil, Date.new(2026, 1, 7)), open_issue(8)]
    evm = build(issues, Date.new(2026, 1, 8), { Date.new(2026, 1, 5) => 0.0 })

    data = ChartDataMaker.evm_chart_data(evm)

    assert(data[:eac_daily].compact.none? { |value| value.to_f.nan? })
    assert_nil ChartDataMaker.eac_daily_axis_max(data)
  end

  # EAC is not known on these days: it was drawn as 0, or as an endless value
  def test_daily_eac_has_no_value_on_the_days_with_only_ev_or_only_ac
    ev_first = [closed_issue(8, Date.new(2026, 1, 5)), open_issue(8), closed_issue(4, Date.new(2026, 1, 7))]
    costs = { Date.new(2026, 1, 5) => 0.0, Date.new(2026, 1, 7) => 8.0 }
    ac_first = [open_issue(8), closed_issue(nil, Date.new(2026, 1, 6)), closed_issue(4, Date.new(2026, 1, 7))]

    # Jan 7: the first day with both; Jan 8: the basis date
    assert_equal %w[2026-01-07 2026-01-08], eac_daily_labels(build(ev_first, Date.new(2026, 1, 8), costs))
    assert_equal %w[2026-01-07 2026-01-08],
                 eac_daily_labels(build(ac_first, Date.new(2026, 1, 8), { Date.new(2026, 1, 6) => 4.0 }))
  end

  # EV 0.5h and AC 125h: CPI is 0.00 as it is shown, and there is no EAC either
  def test_daily_eac_has_no_value_on_the_days_cpi_is_shown_as_zero
    evm = build(tiny_progress_issues, Date.new(2026, 1, 9), { Date.new(2026, 1, 6) => 125.0 })

    assert_equal [0.0, nil], [evm.today_cpi, evm.eac]
    assert_empty eac_daily_labels(evm)
  end

  def test_es_tv_and_tpi_are_nil_when_bac_is_zero
    evm = build_evm([january_issue(nil)], Date.new(2026, 1, 6))

    assert_equal [nil, nil, nil, nil], [evm.today_es, evm.today_tv, evm.today_tpi, evm.teac]
  end

  def test_tcpi_is_nil_when_no_issue_has_estimated_time
    assert_nil build([open_issue(0)], Date.new(2026, 1, 7)).tcpi
  end

  def test_tcpi_is_nil_when_ac_has_reached_bac
    issues = [closed_issue(8, Date.new(2026, 1, 6)), open_issue(8)]
    evm = build(issues, Date.new(2026, 1, 7), { Date.new(2026, 1, 6) => 16.0 })

    assert_nil evm.tcpi
    assert_nil evm.tcpi(8)
  end

  def test_tcpi_is_nil_when_a_finished_project_used_exactly_bac
    evm = build([closed_issue(8, Date.new(2026, 1, 6))], Date.new(2026, 1, 7), { Date.new(2026, 1, 6) => 8.0 })

    assert_nil evm.tcpi
  end

  def test_tpi_is_nil_when_finished_before_the_planned_start_date
    issue = closed_issue(8, Date.new(2026, 1, 6), Date.new(2026, 2, 2), Date.new(2026, 2, 6))
    evm = build([issue], Date.new(2026, 2, 3))

    assert_equal 0, evm.today_at
    assert_nil evm.today_tpi
    assert_nil evm.teac
    assert_nil evm.tvac
  end

  def test_tpi_is_nil_on_a_status_date_before_the_planned_start_date
    evm = build([open_issue(8, Date.new(2026, 2, 2), Date.new(2026, 2, 6))], Date.new(2026, 1, 30))

    assert_equal [0, 0], [evm.today_es, evm.today_at]
    assert_nil evm.today_tpi
    assert_nil evm.teac
  end

  def test_teac_and_tvac_are_nil_when_nothing_is_earned
    evm = build([open_issue(8)], Date.new(2026, 1, 7))

    assert_equal 0, evm.today_tpi
    assert_nil evm.teac
    assert_nil evm.tvac
  end

  def test_tcpi_is_nil_when_ac_is_over_bac
    issues = [closed_issue(8, Date.new(2026, 1, 6)), open_issue(8)]
    evm = build(issues, Date.new(2026, 1, 7), { Date.new(2026, 1, 6) => 20.0 })

    assert_nil evm.tcpi
    assert_nil evm.tcpi(8)
  end

  def test_performance_chart_has_no_value_where_the_divisor_is_zero
    evm = build([open_issue(8)], Date.new(2026, 1, 7))

    data = ChartDataMaker.performance_chart_data(evm)

    assert_equal [nil, nil, 0.0], data[:spi]
    assert_equal [nil, nil, nil], data[:cpi]
    assert_equal [nil, nil, nil], data[:cr]
  end
end
