require File.expand_path("issue_data_fetcher_scenario", __dir__)

# Tests of IssueDataFetcher (lib/issue_data_fetcher.rb), part 2: incomplete issues, project metrics and
# counts, the issue tree and journals, and the difference from a baseline.
# See IssueDataFetcherScenario for the data.
class IssueDataFetcherSummaryTest < ActiveSupport::TestCase
  include IssueDataFetcherScenario

  # "Closed" of the fixtures of Redmine (is_closed)
  CLOSED_STATUS = 5

  # ---- incomplete issues ------------------------------------------------------

  def test_incomplete_issues_are_the_open_issues_due_by_the_basis_date_earliest_due_date_first
    expected = [@sub, @issue1, @child1].map(&:id)

    assert_equal expected, @fetcher.incomplete_project_issues(@project, Date.new(2026, 1, 20)).map(&:id)
  end

  def test_incomplete_issues_leave_out_the_issues_due_after_the_basis_date
    assert_equal ids(:sub), @fetcher.incomplete_project_issues(@project, Date.new(2026, 1, 8)).map(&:id)
    assert_empty @fetcher.incomplete_project_issues(@project, Date.new(2026, 1, 7))
  end

  def test_an_issue_closed_before_the_basis_date_is_complete_and_one_closed_after_it_is_not
    update_issue_columns(@sub, status_id: CLOSED_STATUS, closed_on: Time.utc(2026, 1, 12, 3))
    update_issue_columns(@issue1, status_id: CLOSED_STATUS, closed_on: Time.utc(2026, 1, 25, 3))

    assert_equal ids(:issue1, :child1), @fetcher.incomplete_project_issues(@project, Date.new(2026, 1, 20)).map(&:id).sort
  end

  def test_an_issue_closed_on_the_basis_date_is_complete
    update_issue_columns(@child1, status_id: CLOSED_STATUS, closed_on: Time.utc(2026, 1, 20, 12))

    assert_not_includes @fetcher.incomplete_project_issues(@project, Date.new(2026, 1, 20)).map(&:id), @child1.id
  end

  # A status made a closed one after the issues were closed, or imported issues: closed
  # without closed_on. They are finished, not incomplete.
  def test_a_closed_issue_without_the_closed_date_is_complete
    update_issue_columns(@sub, status_id: CLOSED_STATUS, closed_on: nil)

    assert_not_includes @fetcher.incomplete_project_issues(@project, Date.new(2026, 1, 20)).map(&:id), @sub.id
  end

  # Closed once and opened again: the closed date stays, but the issue is not finished.
  def test_a_reopened_issue_is_incomplete
    update_issue_columns(@sub, status_id: 2, closed_on: Time.utc(2026, 1, 12, 3))

    assert_includes @fetcher.incomplete_project_issues(@project, Date.new(2026, 1, 20)).map(&:id), @sub.id
  end

  def test_the_overdue_issues_are_those_due_before_the_basis_date
    issues = @fetcher.incomplete_project_issues(@project, Date.new(2026, 1, 20))

    # sub (due 01-08) and issue1 (01-09) are overdue; child1 is due on the basis date
    assert_equal 2, @fetcher.overdue_issue_count(issues, Date.new(2026, 1, 20))
  end

  def test_an_issue_with_100_percent_done_is_complete
    update_issue_columns(@issue1, done_ratio: 100)

    assert_not_includes @fetcher.incomplete_project_issues(@project, Date.new(2026, 1, 20)).map(&:id), @issue1.id
  end

  # ---- project metrics and counts --------------------------------------------

  def test_total_and_target_issue_count_are_the_counts_of_all_and_of_the_counted_issues
    assert_equal 10, @fetcher.total_issue_count(@project)
    assert_equal 7, @fetcher.target_issue_count(@project)
  end

  # The issues that are not counted: no dates, no start date, and the one with a start date but
  # neither a due date nor a version (its condition is NULL, not false).
  # ---- parent issues that hold estimated time ----------------------------------

  def test_a_parent_with_estimated_time_of_its_own_is_listed
    update_issue_columns(@parent, estimated_hours: 5)

    assert_equal [@parent.id], @fetcher.parent_issues_with_hours(@project).map(&:id)
    assert_equal({ count: 1, hours: 5.0 }, @fetcher.parent_hours_summary(@project))
  end

  def test_a_parent_without_estimated_time_is_not_listed_and_children_with_it_are_not_either
    # the scenario: the parent has no hours, its children have 8h and 12h
    assert_empty @fetcher.parent_issues_with_hours(@project)
    assert_equal({ count: 0, hours: 0.0 }, @fetcher.parent_hours_summary(@project))
  end

  def test_a_parent_of_a_sub_project_is_listed_for_the_project_but_not_for_another_project
    sub_parent = create_scenario_issue(@sub_project, "sub parent", [Date.new(2026, 1, 6), Date.new(2026, 1, 8)], 3)
    create_scenario_issue(@sub_project, "sub child", [Date.new(2026, 1, 6), Date.new(2026, 1, 7)], 2,
                          parent_issue_id: sub_parent.id)

    assert_equal [sub_parent.id], @fetcher.parent_issues_with_hours(@project).map(&:id)
    assert_empty @fetcher.parent_issues_with_hours(@other_project)
  end

  def test_a_parent_is_listed_whether_or_not_it_has_dates
    update_issue_columns(@parent, estimated_hours: 5, start_date: nil, due_date: nil)

    assert_equal [@parent.id], @fetcher.parent_issues_with_hours(@project).map(&:id)
  end

  def test_excluded_issues_are_the_issues_that_are_not_counted
    assert_equal ids(:undated, :nodate, :no_start), @fetcher.excluded_issues(@project).map(&:id).sort
    assert_equal 3, @fetcher.exclude_issue_count(@project)
  end

  def test_project_metrics
    evm = CalculateEvmLogic::CalculateEvm.new(nil, @fetcher.evm_issues(@project), @fetcher.evm_costs(@project),
                                              basis_date: Date.new(2026, 1, 20), working_hours: 8, forecast: true,
                                              etc_method: "method2", exclude_holiday: false, region: nil)

    metrics = @fetcher.project_metrics(@project, evm)

    assert_equal %i[total_issue_ids target_issue_ids plan_start_date plan_due_date actual_start_date state
                    due_date_difference], metrics.keys
    assert_equal [10, 7], [metrics[:total_issue_ids], metrics[:target_issue_ids]]
    assert_equal [Date.new(2026, 1, 5), Date.new(2026, 2, 6), Date.new(2026, 1, 6)],
                 [metrics[:plan_start_date], metrics[:plan_due_date], metrics[:actual_start_date]]
    assert_equal [%i[progress within_duration], 18], [metrics[:state], metrics[:due_date_difference]]
  end

  def test_count_version_list
    assert_equal({ "Release 1" => 1, "Late" => 1 }, @fetcher.count_version_list(@project))
  end

  def test_count_assignee_list
    counts = @fetcher.count_assignee_list(@project).map { |name, count| [name.to_s, count] }

    assert_equal [["B Team", 1], ["John Smith", 5], ["no assigned", 1]], counts.sort
  end

  def test_count_tracker_list
    assert_equal({ "Bug" => 3, "Feature request" => 4 }, @fetcher.count_tracker_list(@project))
  end

  # ---- issue tree and journals -----------------------------------------------

  # The journals of one issue, as issue_journals_by_issue returns them
  def journals_of(issue, basis_date)
    @fetcher.issue_journals_by_issue([issue.id], basis_date).fetch(issue.id, [])
  end

  def test_the_journals_are_the_done_ratio_changes_until_the_end_of_the_basis_date_oldest_first
    first = Journal.where(journalized_id: @issue1.id).order(:id).last # 50% on 2026-01-07
    note = create_journal(@issue1, Time.utc(2026, 1, 7, 2), notes: "only a note")
    second = create_journal(@issue1, Time.utc(2026, 1, 9, 3), done_ratio: %w[50 80])

    assert_equal [first.id, second.id], journals_of(@issue1, Date.new(2026, 1, 10)).map(&:id)
    assert_equal [first.id], journals_of(@issue1, Date.new(2026, 1, 8)).map(&:id)
    assert_empty journals_of(@issue1, Date.new(2026, 1, 6))
    assert_not_includes journals_of(@issue1, Date.new(2026, 1, 10)).map(&:id), note.id
  end

  def test_the_journals_leave_out_journals_of_other_objects_with_the_same_id
    # rubocop:disable Rails/SkipsModelValidations
    other = Journal.insert!({ journalized_type: "Project", journalized_id: @issue1.id, user_id: 2,
                              created_on: Time.utc(2026, 1, 8, 3), private_notes: false })
    JournalDetail.insert!({ journal_id: other.rows.first.first, property: "attr", prop_key: "done_ratio",
                            old_value: "0", value: "90" })
    # rubocop:enable Rails/SkipsModelValidations

    assert_not_includes journals_of(@issue1, Date.new(2026, 1, 10)).map(&:id), other.rows.first.first
  end

  def test_issue_journals_by_issue_are_the_journals_of_each_issue_read_alone
    create_journal(@issue1, Time.utc(2026, 1, 9, 3), done_ratio: %w[50 80])
    create_journal(@issue2, Time.utc(2026, 1, 13, 3), done_ratio: %w[0 40])
    create_journal(@issue2, Time.utc(2026, 1, 20, 3), done_ratio: %w[40 70])
    basis_date = Date.new(2026, 1, 15)

    journals = @fetcher.issue_journals_by_issue([@issue1.id, @issue2.id, @dated.id], basis_date)

    [@issue1, @issue2].each do |issue|
      assert_equal journals_of(issue, basis_date).map(&:id), journals[issue.id].map(&:id)
    end
    assert_not journals.key?(@dated.id)
  end

  def test_issue_journals_by_issue_is_empty_without_issues
    assert_no_queries { assert_equal({}, @fetcher.issue_journals_by_issue([], Date.new(2026, 1, 15))) }
  end

  # ---- difference from a baseline --------------------------------------------

  def test_diff_new_issues_are_the_issues_that_are_not_in_the_baseline
    actual = { @issue1.id => { x: 1 }, @issue2.id => { x: 2 }, @dated.id => { x: 3 } }
    baseline = { @issue1.id => { x: 1 } }

    assert_equal ids(:issue2, :dated), sorted_ids(@fetcher.diff_new_issues(actual, baseline))
  end

  def test_diff_modify_issues_are_the_issues_in_both_with_other_values
    actual = { @issue1.id => { x: 1 }, @issue2.id => { x: 2 }, @dated.id => { x: 3 } }
    baseline = { @issue1.id => { x: 1 }, @issue2.id => { x: 9 }, @sub.id => { x: 4 } }

    assert_equal ids(:issue2), sorted_ids(@fetcher.diff_modify_issues(actual, baseline))
  end

  def test_diff_remove_issues_are_the_issues_only_in_the_baseline_in_the_baseline_order
    actual = { @issue1.id => { x: 1 } }
    baseline = { @sub.id => { x: 1 }, @issue1.id => { x: 1 }, @issue2.id => { x: 2 }, 0 => { x: 3 } }

    assert_equal [@sub.id, @issue2.id], @fetcher.diff_remove_issues(actual, baseline).map(&:id)
  end
end
