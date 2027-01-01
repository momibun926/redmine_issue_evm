require File.expand_path("evm_calculation_test_helper", __dir__)

# The first date of the charts and of the CSV (CalculateEvm#chart_start_date and
# CsvExport#csv_start_date), and the EV that was earned before it.
class EvmChartStartDateTest < ActiveSupport::TestCase
  include EvmCalculationBuilder

  def test_the_performance_chart_makes_no_days_before_the_chart
    old = january_issue(8.0)
    old.done_ratio = 50
    old.created_on = Time.utc(2020, 1, 1, 3)

    evm = build_evm([old], Date.new(2026, 1, 6))
    ev = ChartDataMaker.performance_chart_source(evm).first

    assert_equal Date.new(2026, 1, 5), ev.keys.min
    assert_equal 4.0, ev[Date.new(2026, 1, 5)]
  end

  # work was recorded after the basis date only, which is before the plan: the EV of the
  # creation date is on the basis date
  def test_the_chart_and_the_csv_have_the_ev_of_a_basis_date_before_all_the_records
    evm = build_evm([issue_closed_after_the_basis_date], Date.new(2026, 1, 2), { Date.new(2026, 1, 21) => 1.0 })

    chart = ChartDataMaker.evm_chart_data(evm)
    csv = CSV.parse(evm.to_csv)

    assert_equal ["2026-01-02", 4.0], [chart[:labels].first, chart[:ev].first]
    assert_equal ["2026-01-02", "4.00"], [csv[0][1], csv[2][1]]
  end

  private

  # created half done years ago, closed on 2026-01-20
  def issue_closed_after_the_basis_date
    FakeIssue.new(Date.new(2026, 2, 2), Date.new(2026, 2, 6), 8.0, 50, Time.utc(2026, 1, 20, 3), false, [], 1,
                  Time.utc(2020, 1, 1, 3))
  end
end
