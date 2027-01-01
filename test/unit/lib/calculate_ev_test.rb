require File.expand_path("evm_calculation_test_helper", __dir__)

# Unit tests for CalculateEv (Earned Value).
#
# calculate_earned_value (lib/calculate_ev.rb) branches on three cases per issue:
#   1. closed issue -> EV built from its done ratios (EvDoneRatios), 100% on the close date
#   2. open issue   -> EV built from its done ratios, also when the ratio is 0 now
#   3. open parent whose done ratio comes from its children and is 0 -> nothing
#
# A parent issue does not earn the hours of its children: they are issues of the
# calculation too, and each of them earns its own estimated hours.
#
# See evm_calculation_test_helper.rb for FakeIssue/FakeJournal and for why
# journals_of is stubbed instead of hitting the database.
class CalculateEvTest < ActiveSupport::TestCase
  def test_closed_issue_builds_ev_from_its_journal_history_and_the_close_date
    # done_ratio journal: 0% -> 60% on Jan 2, then closed (=100%) on Jan 4
    issue = FakeIssue.new(nil, nil, 10.0, 100,
                          Time.utc(2026, 1, 4, 3, 0, 0), false,
                          [FakeJournal.new(Time.utc(2026, 1, 2, 1, 0, 0), 60)])

    ev = CalculateEv.new(Date.new(2026, 1, 10), [issue])

    assert_equal 6.0, ev.daily[Date.new(2026, 1, 2)]
    assert_equal 4.0, ev.daily[Date.new(2026, 1, 4)]
    assert_equal 10.0, ev.today_value
    assert_equal Date.new(2026, 1, 2), ev.min_date
    assert_equal Date.new(2026, 1, 4), ev.max_date
  end

  def test_open_issue_with_a_positive_done_ratio_builds_ev_from_its_journal_history
    issue = FakeIssue.new(nil, nil, 8.0, 40, nil, false,
                          [FakeJournal.new(Time.utc(2026, 1, 3, 0, 0, 0), 40)])

    ev = CalculateEv.new(Date.new(2026, 1, 10), [issue])

    assert_equal 3.2, ev.daily[Date.new(2026, 1, 3)]
    assert_equal 3.2, ev.today_value
  end

  def test_multiple_journal_entries_only_add_the_incremental_ratio_change
    # 0% -> 20% (Jan2) -> 70% (Jan4) -> closed/100% (Jan6)
    issue = FakeIssue.new(nil, nil, 10.0, 100, Time.utc(2026, 1, 6, 0, 0, 0), false,
                          [FakeJournal.new(Time.utc(2026, 1, 2, 0, 0, 0), 20),
                           FakeJournal.new(Time.utc(2026, 1, 4, 0, 0, 0), 70)])

    ev = CalculateEv.new(Date.new(2026, 1, 10), [issue])

    assert_equal 2.0, ev.daily[Date.new(2026, 1, 2)]
    assert_equal 5.0, ev.daily[Date.new(2026, 1, 4)]
    assert_equal 3.0, ev.daily[Date.new(2026, 1, 6)]
    assert_equal 10.0, ev.today_value
  end

  # The child is an issue of the calculation too and earns its own estimated hours:
  # crediting its parent with them as well would count them twice. The parent is a
  # heading without estimated hours, whose done ratio Redmine takes from the child.
  def test_parent_issue_of_a_closed_child_earns_nothing_of_its_own
    closed_on = Time.utc(2026, 1, 4, 3, 0, 0)
    child = FakeIssue.new(nil, nil, 12.0, 100, closed_on, false, [])
    parent = FakeIssue.new(nil, nil, nil, 100, nil, true,
                           [FakeJournal.new(Time.utc(2026, 1, 4, 3, 0, 0), 100)])

    ev = CalculateEv.new(Date.new(2026, 1, 10), [parent, child])

    assert_equal 12.0, ev.today_value
  end

  # Estimated hours that a parent holds itself are earned by its own done ratio.
  def test_parent_issue_with_estimated_hours_earns_them_by_its_done_ratio
    parent = FakeIssue.new(nil, nil, 10.0, 50, nil, true,
                           [FakeJournal.new(Time.utc(2026, 1, 4, 3, 0, 0), 50)])

    ev = CalculateEv.new(Date.new(2026, 1, 10), [parent])

    assert_equal 5.0, ev.today_value
  end

  def test_state_is_no_work_when_there_are_no_issues
    ev = CalculateEv.new(Date.new(2026, 1, 10), [])

    assert_equal :no_work, ev.state(nil)
  end

  def test_state_is_progress_for_an_issue_still_short_of_full_progress
    issue = FakeIssue.new(nil, nil, 8.0, 40, nil, false,
                          [FakeJournal.new(Time.utc(2026, 1, 3, 0, 0, 0), 40)])

    ev = CalculateEv.new(Date.new(2026, 1, 10), [issue])

    assert_equal :progress, ev.state(nil)
  end

  def test_state_is_finished_when_every_issue_is_closed
    issue = FakeIssue.new(nil, nil, 10.0, 100, Time.utc(2026, 1, 4, 3, 0, 0), false,
                          [FakeJournal.new(Time.utc(2026, 1, 2, 1, 0, 0), 60)])

    ev = CalculateEv.new(Date.new(2026, 1, 10), [issue])

    assert_equal :finished, ev.state(nil)
  end
end
