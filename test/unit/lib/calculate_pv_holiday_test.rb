require File.expand_path("evm_calculation_test_helper", __dir__)

# CalculatePv with exclude_holiday on/off. calculate_pv_test.rb only ever runs
# with exclude_holiday = false; this covers the other branch of
# EvmWorkingDays#working_days as CalculatePv uses it (spreading the estimate over
# working days only, and counting SAC / rest days in working days).
#
# Mon Jun 15 .. Sun Jun 21, 2026 is used because nothing in that week is a
# public holiday in :jp, so the result only depends on the non-working days of
# Redmine (Saturday and Sunday by default).
class CalculatePvHolidayTest < ActiveSupport::TestCase
  # Host for the EvmWorkingDays mixin, to look the days of an issue up on its own
  class WorkingDaysHost
    include EvmWorkingDays
  end

  def setup
    @issue = FakeIssue.new(Date.new(2026, 6, 15), Date.new(2026, 6, 21), 10.0)
  end

  def test_estimate_is_spread_over_working_days_only_when_holidays_are_excluded
    pv = CalculatePv.new(Date.new(2026, 6, 19), [@issue], :jp, true)

    # 10h over 5 working days = 2h/day, nothing on Sat/Sun
    assert_equal 5, pv.sac
    assert_equal 10.0, pv.bac
    assert_equal 10.0, pv.today_value
    assert_equal Date.new(2026, 6, 15), pv.start_date
    # the plan ends on the due date of the issue, a Sunday, without PV on it
    assert_equal Date.new(2026, 6, 21), pv.due_date
    assert_equal 0.0, pv.daily[pv.due_date]
  end

  def test_the_non_working_days_of_redmine_decide_the_working_days
    # Only Sunday is a non-working day: 10h over Mon..Sat = 6 working days
    pv = with_settings(non_working_week_days: %w[7]) { CalculatePv.new(Date.new(2026, 6, 20), [@issue], :jp, true) }

    assert_equal 6, pv.sac
    assert_in_delta 10.0 / 6, pv.daily[Date.new(2026, 6, 20)], 1e-9
    assert_equal 0.0, pv.daily[Date.new(2026, 6, 21)]
  end

  def test_estimate_is_spread_over_all_days_when_holidays_are_not_excluded
    pv = CalculatePv.new(Date.new(2026, 6, 19), [@issue], :jp, false)

    assert_equal 7, pv.sac
    assert_equal 10.0, pv.bac
    assert_equal Date.new(2026, 6, 21), pv.due_date
    # 5 of the 7 days (10/7 h each) have elapsed on Fri Jun 19
    assert_in_delta 10.0 * 5 / 7, pv.today_value, 1e-9
  end

  def test_rest_days_count_only_working_days_when_holidays_are_excluded
    # Wed Jun 17: remaining Wed..Sun with the weekend excluded = Wed, Thu, Fri
    pv = CalculatePv.new(Date.new(2026, 6, 17), [@issue], :jp, true)

    assert_equal 3, pv.rest_days
  end

  # CalculatePv takes the days of each issue out of the working days of the
  # whole span of the issues, instead of looking them up for each issue: the
  # days must be the same as EvmWorkingDays#working_days gives them, the issue
  # that has no working day at all (Sat..Sun, which spreads over both days)
  # included.
  def test_the_days_of_each_issue_are_those_of_working_days
    basis_date = Date.new(2026, 7, 10)
    issues = [FakeIssue.new(Date.new(2026, 6, 15), Date.new(2026, 6, 21), 10.0),
              FakeIssue.new(Date.new(2026, 6, 20), Date.new(2026, 6, 21), 4.0),
              FakeIssue.new(Date.new(2026, 6, 24), Date.new(2026, 7, 3), 20.0),
              FakeIssue.new(Date.new(2026, 7, 1), Date.new(2026, 7, 1), 3.0)]

    daily = CalculatePv.new(basis_date, issues, :jp, true).daily.except(basis_date)

    expected = daily_of_each_issue(issues)
    assert_equal expected.keys.sort, daily.keys.sort
    expected.each { |date, value| assert_in_delta value, daily[date], 1e-9 }
  end

  # The estimate of each issue spread over its own working days, as
  # CalculatePv did before the days of the span were shared.
  #
  # @return [Hash{Date => Float}] PV of each day
  def daily_of_each_issue(issues)
    host = WorkingDaysHost.new
    issues.each_with_object(Hash.new(0.0)) do |issue, daily|
      days = host.working_days(issue.start_date, issue.due_date, true, :jp)
      days.each { |date| daily[date] += issue.estimated_hours / days.length }
    end
  end
end
