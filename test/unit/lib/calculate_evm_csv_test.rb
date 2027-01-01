require File.expand_path("evm_calculation_test_helper", __dir__)

# Tests of the CSV export of CalculateEvm (lib/calculate_evm_logic/csv_export.rb).
#
# Common fixture: the one of calculate_evm_scenarios_test.rb, one 10h issue
# planned Jan 1-5 2026. Open issue, 40% done on Jan 2 (EV = 4h), spent 6h on
# Jan 2 and 2h on Jan 3 (AC = 8h).
class CalculateEvmCsvTest < ActiveSupport::TestCase
  include EvmCalculationBuilder

  def setup
    @costs = { Date.new(2026, 1, 2) => 6.0, Date.new(2026, 1, 3) => 2.0 }
  end

  def in_progress_issue
    journals = [FakeJournal.new(Time.utc(2026, 1, 2, 1, 0, 0), 40)]
    FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 5), 10.0, 40, nil, false, journals)
  end

  def build(issue, basis_date, costs = @costs)
    build_evm([issue], basis_date, costs)
  end

  def test_to_csv_has_a_date_row_and_cumulative_pv_ev_ac_rows
    evm = build(in_progress_issue, Date.new(2026, 1, 3))

    rows = parse_csv(evm.to_csv)

    assert_equal 4, rows.length
    assert_equal %w[DATE 2026-01-01 2026-01-02 2026-01-03 2026-01-04 2026-01-05], rows[0]
    # cumulative values: PV exists on every planned day, EV/AC only up to the basis date
    assert_equal ["PV", 2.0, 4.0, 6.0, 8.0, 10.0], numeric_row(rows[1])
    assert_equal ["EV", nil, 4.0, 4.0, nil, nil], numeric_row(rows[2])
    assert_equal ["AC", nil, 6.0, 8.0, nil, nil], numeric_row(rows[3])
  end

  def test_to_csv_rounds_cumulative_values_to_two_decimals
    issue = FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 3), 1.0, 0)
    evm = build(issue, Date.new(2026, 1, 3), { Date.new(2026, 1, 2) => 1.0 / 3 })

    rows = parse_csv(evm.to_csv)

    # PV: 1/3 per day accumulated and rounded; AC: 1/3 rounded to 0.33
    assert_equal ["PV", 0.33, 0.67, 1.0], numeric_row(rows[1])
    assert_equal ["AC", nil, 0.33, 0.33], numeric_row(rows[3])
  end

  # EV and AC have nothing to show after the basis date: the columns end with the plan
  def test_to_csv_ends_with_the_plan_when_work_was_done_after_the_basis_date
    evm = build(in_progress_issue, Date.new(2026, 1, 3), { Date.new(2026, 1, 20) => 1.0 })

    assert_equal "2026-01-05", Date.parse(parse_csv(evm.to_csv)[0].last).iso8601
  end

  # overdue: the work after the due date and until the basis date has its columns
  def test_to_csv_keeps_the_work_done_after_the_due_date
    evm = build(in_progress_issue, Date.new(2026, 1, 25), { Date.new(2026, 1, 2) => 6.0, Date.new(2026, 1, 20) => 3.0 })

    rows = parse_csv(evm.to_csv)

    assert_equal "2026-01-20", Date.parse(rows[0].last).iso8601
    assert_equal 9.0, numeric_row(rows[3]).last
  end

  # closed after both the basis date and the due date: the columns end with the plan
  def test_to_csv_ends_with_the_plan_when_an_issue_was_closed_after_the_basis_date
    issue = FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 5), 10.0, 100, Time.utc(2026, 1, 20, 3, 0, 0))
    evm = build(issue, Date.new(2026, 1, 3))

    assert_equal "2026-01-05", Date.parse(parse_csv(evm.to_csv)[0].last).iso8601
  end

  private

  # Redmine's CSV helper picks the column separator (and encoding) from the
  # current locale; read whichever one was used instead of assuming ",".
  def parse_csv(csv)
    lines = csv.split(/\r?\n/)
    separator = lines.first[/\ADATE(.)/, 1]
    lines.map { |line| line.split(separator, -1) }
  end

  def numeric_row(row)
    [row.first] + row.drop(1).map { |cell| cell.empty? ? nil : cell.tr(",", ".").to_f }
  end
end
