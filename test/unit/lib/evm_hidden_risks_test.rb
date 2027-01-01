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
    # the issues were there on the basis dates of the tests (one created later was not done then)
    Issue.where(project_id: @project.id).update_all(created_on: Time.utc(2026, 1, 1)) # rubocop:disable Rails/SkipsModelValidations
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
    record_change(@issue1, { status_id: 2 }, Time.utc(2026, 1, 8, 3))

    assert_group [1, 40.0], risks_on(Date.new(2026, 1, 7)).not_started
    assert_group [0, 0.0], risks_on(Date.new(2026, 1, 8)).not_started
  end

  def test_an_issue_closed_after_the_basis_date_is_not_finished_yet
    risks = risks_on(Date.new(2026, 1, 13))

    # issue 2 was created closed (no journal of its status): its status was never New
    assert_group [0, 0.0], risks.not_started
    assert_group [1, 40.0], risks.overdue
  end

  # A status made a closed one after the issues were closed, or imported issues: closed
  # without closed_on. They are finished.
  def test_a_closed_issue_without_the_closed_date_is_finished
    update_issue_columns(@issue1, status_id: 5, closed_on: nil)

    assert_group [0, 0.0], risks_on(Date.new(2026, 1, 12)).overdue
  end

  # Closed once and opened again: the closed date stays, but the issue is not finished.
  def test_a_reopened_issue_is_not_finished
    update_issue_columns(@issue1, status_id: 2, closed_on: Time.utc(2026, 1, 8, 3))

    assert_group [1, 40.0], risks_on(Date.new(2026, 1, 12)).overdue
  end

  def test_an_issue_done_100_percent_is_finished
    update_issue_columns(@issue1, done_ratio: 100)

    assert_group [0, 0.0], risks_on(Date.new(2026, 1, 12)).overdue
  end

  def test_an_issue_done_100_percent_after_the_basis_date_is_not_finished_yet
    record_change(@issue1, { done_ratio: 100 }, Time.utc(2026, 1, 20, 3))
    create_time_entry(@issue1, Date.new(2026, 1, 8), 30) # 46h spent of 40h

    before = risks_on(Date.new(2026, 1, 12))
    assert_group [1, 40.0], before.overdue
    assert_group [1, 6.0], before.overrun_open
    assert_group [0, 0.0], before.overrun_closed

    after = risks_on(Date.new(2026, 1, 20))
    assert_group [0, 0.0], after.overdue
    assert_group [1, 6.0], after.overrun_closed
  end

  def test_an_issue_done_100_percent_on_the_basis_date_is_finished_even_if_lowered_later
    record_change(@issue1, { done_ratio: 100 }, Time.utc(2026, 1, 9, 3))
    record_change(@issue1, { done_ratio: 80 }, Time.utc(2026, 1, 20, 3))

    assert_group [0, 0.0], risks_on(Date.new(2026, 1, 12)).overdue
  end

  # The done ratio of the statuses: Redmine records it when the status changes.
  def test_the_done_ratio_of_the_statuses_is_that_of_the_basis_date
    IssueStatus.where(id: 2).update_all(default_done_ratio: 100) # rubocop:disable Rails/SkipsModelValidations
    with_settings issue_done_ratio: "issue_status" do
      record_change(@issue1, { status_id: 2 }, Time.utc(2026, 1, 20, 3))

      assert_group [1, 40.0], risks_on(Date.new(2026, 1, 12)).overdue
      assert_group [0, 0.0], risks_on(Date.new(2026, 1, 20)).overdue
    end
  end

  def test_the_overruns_are_the_hours_over_the_estimate
    create_time_entry(@issue1, Date.new(2026, 1, 8), 30) # 46h spent of 40h
    create_time_entry(@issue2, Date.new(2026, 1, 13), 20) # 24h spent of 20h

    risks = risks_on(Date.new(2026, 1, 20))

    assert_group [1, 6.0], risks.overrun_open
    assert_group [1, 4.0], risks.overrun_closed
  end

  # 0.1 + 0.2 is 0.30000000000000004
  def test_the_error_of_the_sum_of_the_spent_time_is_not_an_overrun
    update_issue_columns(@issue2, estimated_hours: 0.3)
    TimeEntry.where(issue_id: @issue2.id).delete_all
    [0.1, 0.2].each { |hours| create_time_entry(@issue2, Date.new(2026, 1, 13), hours) }

    assert_group [0, 0.0], risks_on(Date.new(2026, 1, 20)).overrun_closed

    create_time_entry(@issue2, Date.new(2026, 1, 13), 0.01)
    assert_equal 1, risks_on(Date.new(2026, 1, 20)).overrun_closed.count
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

  # An issue added after the baseline (issue 1) is not counted, as in SV and CV.
  def test_only_the_issues_of_the_baseline_are_counted
    baseline = create_baseline("Plan", Time.utc(2026, 1, 1),
                               [[@issue2, Date.new(2026, 1, 12), Date.new(2026, 1, 16), 2]])

    risks = EvmHiddenRisks.new(issues, baseline.evmbaselineIssues, Date.new(2026, 1, 20))

    assert_group [0, 0.0], risks.overdue
    assert_equal [@issue2.id], risks.overrun_closed.issues.map(&:id) # 4h spent of 2h
  end

  # As the EVM values: the issues now are the plan.
  def test_a_baseline_without_issues_is_not_used
    assert_group [1, 40.0], EvmHiddenRisks.new(issues, [], Date.new(2026, 1, 12)).overdue
  end

  # The pages of the issues list the issues of the groups: the oldest date of the plan first.
  def test_a_group_holds_its_issues
    later = create_scenario_issue(@project, "Later", [Date.new(2026, 1, 6), Date.new(2026, 1, 10)], 5)
    earlier = create_scenario_issue(@project, "Earlier", [Date.new(2026, 1, 5), Date.new(2026, 1, 7)], 5)

    risks = risks_on(Date.new(2026, 1, 12))

    assert_equal [earlier, @issue1, later].map(&:id), risks.overdue.issues.map(&:id)
  end

  # As in the PV: the due date of the version is that of an issue without one of its own.
  def test_an_issue_without_a_due_date_is_judged_by_the_date_of_its_version
    version = Version.create!(project: @project, name: "Late", effective_date: Date.new(2026, 1, 14))
    issue = create_scenario_issue(@project, "No due date", [Date.new(2026, 1, 5), nil], 5, fixed_version: version)

    assert_not_includes risks_on(Date.new(2026, 1, 14)).overdue.issues, issue
    assert_includes risks_on(Date.new(2026, 1, 15)).overdue.issues, issue
  end

  def test_a_task_without_any_due_date_is_not_overdue
    issue = create_scenario_issue(@project, "No date at all", [Date.new(2026, 1, 5), nil], 5)

    risks = risks_on(Date.new(2026, 1, 20))

    assert_not_includes risks.overdue.issues, issue
    assert_includes risks.not_started.issues, issue
  end

  def test_the_queries_do_not_grow_with_the_issues
    3.times do |i|
      version = Version.create!(project: @project, name: "V#{i}", effective_date: Date.new(2026, 1, 14))
      create_scenario_issue(@project, "Issue #{i}", [Date.new(2026, 1, 5), nil], 5, fixed_version: version)
    end
    loaded = issues

    # the versions, the statuses, the trackers, the changes of the done ratio and of the status,
    # and the spent time
    assert_queries_count(6) { EvmHiddenRisks.new(loaded, nil, Date.new(2026, 1, 12)) }
  end

  def test_the_groups_of_each_card
    risks = risks_on(Date.new(2026, 1, 8))

    assert_equal %i[overdue not_started], risks.groups_of(:sv).keys
    assert_equal %i[overrun_closed overrun_open], risks.groups_of(:cv).keys
    assert_empty risks.groups_of(:spi)
  end

  # As the EV, which has nothing of it on the date: an issue that was not there yet had neither
  # been done nor started
  def test_an_issue_created_after_the_basis_date_was_not_done_or_started_on_it
    done = create_scenario_issue(@project, "Done", [Date.new(2026, 1, 1), Date.new(2026, 1, 4)], 10, done_ratio: 100)
    going = create_scenario_issue(@project, "Going", [Date.new(2026, 1, 1), Date.new(2026, 1, 30)], 10, status_id: 2)
    Issue.where(id: [done.id, going.id]).update_all(created_on: Time.utc(2026, 1, 10)) # rubocop:disable Rails/SkipsModelValidations

    before, on_the_day = [5, 10].map { |day| risks_on(Date.new(2026, 1, day)) }

    assert_equal [true, true], [before.overdue.issues.include?(done), before.not_started.issues.include?(going)]
    assert_equal [false, false], [on_the_day.overdue.issues.include?(done), on_the_day.not_started.issues.include?(going)]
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
end
