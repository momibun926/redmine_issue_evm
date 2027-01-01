require File.expand_path("evm_calculation_test_helper", __dir__)

# The forecast finish date (CompletionForecast#forecast_finish_date).
class CalculateEvmForecastDateTest < ActiveSupport::TestCase
  include EvmCalculationBuilder

  # The done ratio was 80% and was corrected to 40%: the pace is that of the EV now (4h),
  # not of the largest EV there was (8h). ES 2 of AT 10 days: TPI 0.2, TEAC = 5 / 0.2 =
  # 25 days from Jan 1.
  def test_an_overdue_project_counts_from_the_ev_on_the_status_date
    journals = [FakeJournal.new(Time.utc(2026, 1, 2, 1, 0, 0), 80),
                FakeJournal.new(Time.utc(2026, 1, 3, 1, 0, 0), 40)]
    issue = FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 5), 10.0, 40, nil, false, journals)

    evm = build_evm([issue], Date.new(2026, 1, 10))

    assert_equal 4.0, evm.today_ev
    assert_equal Date.new(2026, 1, 25), evm.forecast_finish_date
  end

  # ES 2 of AT 12 days: TEAC = 5 * 12 / 2 = 30 days, not 5 / 0.17 = 29
  def test_teac_is_calculated_from_es_and_at_before_tpi_is_rounded
    issue = FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 5), 10.0, 40, nil, false,
                          [FakeJournal.new(Time.utc(2026, 1, 2, 1, 0, 0), 40)])

    evm = build_evm([issue], Date.new(2026, 1, 12))

    assert_equal [0.17, 30, -25], [evm.today_tpi, evm.teac, evm.tvac]
    assert_equal Date.new(2026, 1, 30), evm.forecast_finish_date
  end

  # 999.6h of 1000h earned is 99.96%, shown as 100.0%: there is still work left
  def test_it_is_not_the_last_date_with_ev_while_work_is_left
    issues = [[999.6, 100, Time.utc(2026, 1, 2, 3, 0, 0)], [0.4, 0, nil]].map do |hours, ratio, closed_on|
      FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 5), hours, ratio, closed_on, false, [])
    end

    evm = build_evm(issues, Date.new(2026, 1, 6))

    assert_equal 100.0, evm.complete_ev
    assert_equal Date.new(2026, 1, 6), evm.forecast_finish_date
  end

  # the issue without hours was closed later: the plan was finished on 01-05, the date of its journal
  def test_the_forecast_finish_date_of_a_finished_plan_is_the_finished_date
    issues = [january_issue(10.0, ratio: 100, closed_on: Time.utc(2026, 1, 6, 3)),
              january_issue(0.0, ratio: 100, closed_on: Time.utc(2026, 3, 2, 3))]

    evm = build_evm(issues, Date.new(2026, 1, 7))

    assert_equal Date.new(2026, 1, 5), evm.forecast_finish_date
  end

  def test_ev_below_0_05_hours_is_work_done_for_the_forecast
    evm = build_evm([january_issue(1.0, ratio: 4)], Date.new(2026, 1, 6))

    assert_equal 0.0, evm.today_ev
    assert_not_equal evm.pv.due_date, evm.forecast_finish_date
  end

  def test_a_finished_plan_below_0_05_hours_has_the_finished_date_as_the_forecast
    evm = build_evm([january_issue(0.04, ratio: 100)], Date.new(2026, 1, 6))

    assert_equal Date.new(2026, 1, 5), evm.forecast_finish_date
  end
end
