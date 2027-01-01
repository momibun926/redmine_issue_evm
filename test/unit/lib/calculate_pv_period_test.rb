require File.expand_path("evm_calculation_test_helper", __dir__)

# The planned start and due date of CalculatePv: the dates of the issues with
# estimated hours, also when they are not working days.
class CalculatePvPeriodTest < ActiveSupport::TestCase
  def setup
    @issue = FakeIssue.new(Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0, 0)
  end

  def test_an_issue_without_hours_does_not_widen_the_plan
    milestone = FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 12, 31), 0.0, 0)
    blank = FakeIssue.new(Date.new(2025, 12, 1), Date.new(2027, 1, 31), nil, 0)

    pv = plan([@issue, milestone, blank], Date.new(2026, 1, 7))

    assert_equal [Date.new(2026, 1, 5), Date.new(2026, 1, 9), 5], [pv.start_date, pv.due_date, pv.sac]
    assert_equal 40.0, pv.bac
  end

  def test_without_any_hours_the_plan_is_that_of_all_the_issues
    pv = plan([FakeIssue.new(Date.new(2026, 1, 5), Date.new(2026, 1, 9), 0.0, 0)], Date.new(2026, 1, 7))

    assert_equal [Date.new(2026, 1, 5), Date.new(2026, 1, 9)], [pv.start_date, pv.due_date]
  end

  # 2026-01-10 is a Saturday
  def test_a_due_date_on_a_day_off_stays_and_is_not_overdue_on_that_day
    with_settings non_working_week_days: %w[6 7] do
      issue = FakeIssue.new(Date.new(2026, 1, 5), Date.new(2026, 1, 10), 10.0, 0)
      pv = plan([issue], Date.new(2026, 1, 10), exclude_holiday: true)

      assert_equal [Date.new(2026, 1, 10), :within_duration, 5], [pv.due_date, pv.state, pv.sac]
      assert_equal 10.0, pv.cumulative[pv.due_date].round(1)
    end
  end

  # 2026-01-03 is a Saturday: ES counts from the first working day
  def test_a_start_date_on_a_day_off_adds_no_day_to_es
    with_settings non_working_week_days: %w[6 7] do
      pv = plan([FakeIssue.new(Date.new(2026, 1, 3), Date.new(2026, 1, 9), 50.0, 0)], Date.new(2026, 1, 7), exclude_holiday: true)

      assert_equal Date.new(2026, 1, 3), pv.start_date
      assert_equal 1.5, pv.today_es(15.0).round(1)
    end
  end

  private

  def plan(issues, basis_date, exclude_holiday: false)
    CalculatePv.new(basis_date, issues, "jp", exclude_holiday)
  end
end
