require File.expand_path("../../functional/evm_functional_test_helper", __dir__)

# EvmHiddenRisks: the delays and overruns that the totals of SV and CV can hide.
#
# The scenario project (see EvmFunctionalTestSupport):
#   issue 1  2026-01-05 .. 01-09, 40h, status New, 50% done on 01-07, 16h spent
#   issue 2  2026-01-12 .. 01-16, 20h, closed on 01-14, 4h spent
class EvmHiddenRisksTest < ActiveSupport::TestCase
  include EvmFunctionalTestSupport

  def setup
    User.current = nil
    @project = create_evm_scenario_project
  end

  def test_an_issue_started_but_still_new_is_not_started
    risks = risks_on(Date.new(2026, 1, 8))

    assert_group [1, 40.0], risks.not_started
    assert_group [0, 0.0], risks.overdue
  end

  def test_an_issue_due_before_the_basis_date_and_not_finished_is_overdue
    risks = risks_on(Date.new(2026, 1, 12))

    assert_group [1, 40.0], risks.overdue
    assert_group [0, 0.0], risks.not_started, "an overdue issue is not counted again as not started"
  end

  def test_an_issue_due_on_the_basis_date_is_not_overdue_yet
    assert_group [0, 0.0], risks_on(Date.new(2026, 1, 9)).overdue
  end

  def test_an_issue_is_judged_by_its_status_on_the_basis_date
    record_status(@issue1, 2, Time.utc(2026, 1, 8, 3))

    assert_group [1, 40.0], risks_on(Date.new(2026, 1, 7)).not_started
    assert_group [0, 0.0], risks_on(Date.new(2026, 1, 8)).not_started
  end

  def test_an_issue_closed_after_the_basis_date_is_not_finished_yet
    risks = risks_on(Date.new(2026, 1, 13))

    # issue 2 was created closed (no journal of its status): its status was never New
    assert_group [0, 0.0], risks.not_started
    assert_group [1, 40.0], risks.overdue
  end

  def test_an_issue_done_100_percent_is_finished
    update_issue_columns(@issue1, done_ratio: 100)

    assert_group [0, 0.0], risks_on(Date.new(2026, 1, 12)).overdue
  end

  def test_the_overruns_are_the_hours_over_the_estimate
    create_time_entry(@issue1, Date.new(2026, 1, 8), 30) # 46h spent of 40h
    create_time_entry(@issue2, Date.new(2026, 1, 13), 20) # 24h spent of 20h

    risks = risks_on(Date.new(2026, 1, 20))

    assert_group [1, 6.0], risks.overrun_open
    assert_group [1, 4.0], risks.overrun_closed
  end

  def test_the_spent_time_after_the_basis_date_is_not_counted
    create_time_entry(@issue1, Date.new(2026, 1, 9), 30)

    assert_group [0, 0.0], risks_on(Date.new(2026, 1, 8)).overrun_open
    assert_group [1, 6.0], risks_on(Date.new(2026, 1, 9)).overrun_open
  end

  def test_the_spent_time_of_an_issue_without_estimate_is_all_over
    update_issue_columns(@issue1, estimated_hours: nil)

    assert_group [1, 16.0], risks_on(Date.new(2026, 1, 8)).overrun_open
  end

  def test_a_parent_issue_is_not_counted
    parent = create_parent_with_child("Parent", 10)

    risks = risks_on(Date.new(2026, 1, 20))

    # only the child (8h, still New) besides issue 1 (overdue)
    assert_group [1, 8.0], risks.not_started
    assert_not parent.leaf?
  end

  def test_the_plan_of_the_baseline_is_used
    baseline = create_baseline("Plan", Time.utc(2026, 1, 1),
                               [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 16), 10]])

    risks = EvmHiddenRisks.new(issues, baseline.evmbaselineIssues, Date.new(2026, 1, 12))

    assert_group [0, 0.0], risks.overdue
    assert_group [1, 10.0], risks.not_started
    assert_group [1, 6.0], risks.overrun_open
  end

  def test_the_groups_of_each_card
    risks = risks_on(Date.new(2026, 1, 8))

    assert_equal %i[overdue not_started], risks.groups_of(:sv).keys
    assert_equal %i[overrun_closed overrun_open], risks.groups_of(:cv).keys
    assert_empty risks.groups_of(:spi)
  end

  private

  def issues
    Issue.where(project_id: @project.id).to_a
  end

  def risks_on(basis_date)
    EvmHiddenRisks.new(issues, nil, basis_date)
  end

  def assert_group(expected, group, message = nil)
    assert_equal expected, [group.count, group.hours.round(1)], message
  end

  # Change the status with a journal entry created at the given time
  def record_status(issue, status_id, time)
    issue.reload
    issue.init_journal(User.find(2))
    issue.status_id = status_id
    issue.save!
    issue.journals.last.update_columns(created_on: time) # rubocop:disable Rails/SkipsModelValidations
  end
end
