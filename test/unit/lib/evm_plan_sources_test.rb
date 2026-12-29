require File.expand_path("issue_data_fetcher_scenario", __dir__)

# EvmVersionDueDates, EvmBaselinePlans and EvmSpentHours: what several calculations and
# pages read of the issues. See IssueDataFetcherScenario for the data.
class EvmPlanSourcesTest < ActiveSupport::TestCase
  include IssueDataFetcherScenario

  # ---- EvmVersionDueDates ---------------------------------------------------

  def test_the_version_dates_are_of_the_issues_without_a_due_date
    issues = @fetcher.evm_issues(@project).to_a

    dates = assert_queries_count(1) { EvmVersionDueDates.of(issues) }

    assert_equal({ @late.id => Date.new(2026, 2, 6) }, dates)
  end

  def test_no_query_when_every_issue_has_a_due_date
    assert_queries_count(0) { assert_empty EvmVersionDueDates.of([@issue1]) }
  end

  def test_the_pv_does_not_write_the_date_of_the_version_into_the_issue
    pv = CalculatePv.new(Date.new(2026, 1, 20), [@dated], "jp", false)

    assert_equal Date.new(2026, 2, 6), pv.due_date
    assert_nil @dated.due_date
  end

  # ---- EvmSpentHours --------------------------------------------------------

  def test_the_spent_time_is_counted_until_the_basis_date
    create_time_entry(@dated, Date.new(2026, 1, 9), 4)

    assert_equal({ @dated.id => 1.0 }, EvmSpentHours.by_issue([@dated.id, @no_start.id], Date.new(2026, 1, 8)))
    assert_equal({ @dated.id => 5.0 }, EvmSpentHours.by_issue([@dated.id], Date.new(2026, 1, 9)))
  end

  def test_no_query_for_no_issues
    assert_queries_count(0) { assert_empty EvmSpentHours.by_issue([], Date.new(2026, 1, 8)) }
  end

  # ---- EvmBaselinePlans -----------------------------------------------------

  def test_the_plan_of_an_issue_with_a_due_date_is_shown_as_it_is
    plan = plan_until(Date.new(2026, 1, 30))

    assert_equal({ @issue1.id => plan }, EvmBaselinePlans.shown([@issue1, @issue2], { @issue1.id => plan }))
  end

  def test_the_date_of_the_version_is_not_a_difference_when_it_has_not_changed
    shown = EvmBaselinePlans.shown([@dated], { @dated.id => plan_until(@late.effective_date) })

    assert_equal plan_until(nil), shown[@dated.id]
  end

  def test_the_date_of_the_version_is_shown_when_it_has_changed
    plan = plan_until(Date.new(2026, 1, 30))

    shown = EvmBaselinePlans.shown([@dated], { @dated.id => plan })

    assert_equal plan.merge(version_due_date: Date.new(2026, 2, 6)), shown[@dated.id]
  end

  private

  def plan_until(due_date)
    { start_date: Date.new(2026, 1, 8), due_date: due_date, estimated_hours: 6.0 }
  end
end
