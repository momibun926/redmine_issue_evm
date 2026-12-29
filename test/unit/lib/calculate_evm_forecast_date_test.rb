require File.expand_path("evm_calculation_test_helper", __dir__)

# The forecast finish date of an overdue project (CompletionForecast#forecast_finish_date).
class CalculateEvmForecastDateTest < ActiveSupport::TestCase
  # The done ratio was 80% and was corrected to 40%: the rest is counted from the EV now (4h),
  # not from the largest EV there was (8h). SPI is 0.4, so the rest days are
  # ((10 - 4) / 0.4 / 8h).round = 2 -> Jan 10 + 2.
  def test_an_overdue_project_counts_from_the_ev_on_the_status_date
    journals = [FakeJournal.new(Time.utc(2026, 1, 2, 1, 0, 0), 80),
                FakeJournal.new(Time.utc(2026, 1, 3, 1, 0, 0), 40)]
    issue = FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 5), 10.0, 40, nil, false, journals)

    evm = build([issue], Date.new(2026, 1, 10))

    assert_equal 4.0, evm.today_ev
    assert_equal Date.new(2026, 1, 12), evm.forecast_finish_date
  end

  # 999.6h of 1000h earned is 99.96%, shown as 100.0%: there is still work left
  def test_it_is_not_the_last_date_with_ev_while_work_is_left
    issues = [[999.6, 100, Time.utc(2026, 1, 2, 3, 0, 0)], [0.4, 0, nil]].map do |hours, ratio, closed_on|
      FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 5), hours, ratio, closed_on, false, [])
    end

    evm = build(issues, Date.new(2026, 1, 6))

    assert_equal 100.0, evm.complete_ev
    assert_equal Date.new(2026, 1, 6), evm.forecast_finish_date
  end

  private

  def build(issues, basis_date)
    options = { basis_date: basis_date, working_hours: 8, forecast: true, etc_method: "method2",
                exclude_holiday: false, region: nil }
    CalculateEvmLogic::CalculateEvm.new(nil, issues, {}, options)
  end
end
