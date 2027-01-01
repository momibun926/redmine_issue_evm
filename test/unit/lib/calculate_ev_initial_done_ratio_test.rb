require File.expand_path("issue_data_fetcher_scenario", __dir__)
require File.expand_path("evm_calculation_test_helper", __dir__)

# The done ratio an issue was created with has no journal: EV earns it on the
# date the issue was created (EvDoneRatios#initial_done_ratio).
class CalculateEvInitialDoneRatioTest < ActiveSupport::TestCase
  include IssueDataFetcherScenario

  CREATED = Time.utc(2026, 1, 2, 3)

  def setup
    super
    Journal.where(journalized_type: "Issue", journalized_id: @issue1.id).destroy_all
    update_issue_columns(@issue1, created_on: CREATED, done_ratio: 50, estimated_hours: 10.0)
  end

  def test_the_done_ratio_of_a_new_issue_is_earned_on_the_date_it_was_created
    assert_equal 5.0, ev(Date.new(2026, 1, 31)).today_value
    assert_equal 0.0, ev(Date.new(2026, 1, 1)).today_value
  end

  # 50% at the creation, then 80% on 01-09
  def test_the_value_before_the_first_change_is_the_one_of_the_creation
    create_journal(@issue1, Time.utc(2026, 1, 9, 3), done_ratio: %w[50 80])
    update_issue_columns(@issue1, done_ratio: 80)

    assert_equal 5.0, ev(Date.new(2026, 1, 8)).today_value
    assert_equal 8.0, ev(Date.new(2026, 1, 9)).today_value
  end

  def test_a_past_date_keeps_the_value_of_a_done_ratio_lowered_to_zero_later
    create_journal(@issue1, Time.utc(2026, 1, 9, 3), done_ratio: %w[50 0])
    update_issue_columns(@issue1, done_ratio: 0)

    assert_equal 5.0, ev(Date.new(2026, 1, 8)).today_value
    assert_equal 0.0, ev(Date.new(2026, 1, 9)).today_value
  end

  # an old issue does not stretch the chart and the CSV back to its creation
  def test_the_date_of_the_creation_is_not_the_first_date_of_the_chart
    create_journal(@issue1, Time.utc(2026, 1, 9, 3), done_ratio: %w[50 80])
    update_issue_columns(@issue1, done_ratio: 80)
    evm = ev(Date.new(2026, 1, 31))

    assert_equal Date.new(2026, 1, 9), evm.min_date
    evm.show_from(Date.new(2026, 1, 5))
    assert_equal 5.0, evm.cumulative[Date.new(2026, 1, 5)]
    assert_equal evm.cumulative.keys.sort, evm.cumulative.keys
  end

  def test_the_min_date_is_the_basis_date_when_the_only_value_is_the_one_of_the_creation
    assert_equal Date.new(2026, 1, 31), ev(Date.new(2026, 1, 31)).min_date
  end

  def test_the_changes_after_the_basis_date_are_not_read_but_the_first_one
    create_journal(@issue1, Time.utc(2026, 1, 9, 3), done_ratio: %w[50 60])
    create_journal(@issue1, Time.utc(2026, 1, 12, 3), done_ratio: %w[60 80])

    read = CalculateEv.new(Date.new(2026, 1, 8), []).issue_journals_by_issue([@issue1.id])

    assert_equal ["60"], read[@issue1.id].map(&:ratio)
  end

  # the basis date is counted until its last second, for the creation and for the changes
  def test_the_last_second_of_the_basis_date_is_counted
    assert_counted_until(EvmDayEnd.of(Date.new(2026, 1, 8)).change(usec: 0))
  end

  # the day ends where the dates of the records are read: in the time zone of the user
  def test_the_basis_date_ends_in_the_time_zone_of_the_user
    { "Hawaii" => Time.utc(2026, 1, 9, 9, 59, 59), "Tokyo" => Time.utc(2026, 1, 8, 14, 59, 59) }.each do |zone, last|
      User.current = User.find(2)
      User.current.pref.time_zone = zone
      Journal.where(journalized_type: "Issue", journalized_id: @issue1.id).destroy_all

      assert_counted_until(last)
    end
  end

  def assert_counted_until(last)
    update_issue_columns(@issue1, created_on: last, done_ratio: 80)
    assert_equal [0.0, 8.0], [ev(Date.new(2026, 1, 7)).today_value, ev(Date.new(2026, 1, 8)).today_value]

    update_issue_columns(@issue1, created_on: CREATED)
    create_journal(@issue1, last, done_ratio: %w[50 80])
    assert_equal [5.0, 8.0], [ev(Date.new(2026, 1, 7)).today_value, ev(Date.new(2026, 1, 8)).today_value]
  end

  def test_the_list_of_issues_has_the_same_value
    assert_equal({ @issue1.id => 5.0 }, ev(Date.new(2026, 1, 31)).earned_value_by_issue([@issue1.reload]))
  end

  # the done ratio of a parent comes from its children: it is not one of the parent
  def test_a_parent_with_a_derived_done_ratio_earns_nothing_for_its_creation
    parent = FakeIssue.new(Date.new(2026, 1, 1), Date.new(2026, 1, 5), 10.0, 50, nil, true, [], 1, CREATED)

    assert_equal 0.0, CalculateEv.new(Date.new(2026, 1, 31), [parent]).today_value
  end

  # done ratios taken from the statuses: a change of the status is journaled with them
  def test_with_done_ratios_of_the_statuses_the_change_of_the_status_keeps_the_past
    IssueStatus.find(1).update!(default_done_ratio: 10)
    IssueStatus.find(2).update!(default_done_ratio: 60)
    with_settings issue_done_ratio: "issue_status" do
      issue = Issue.generate!(project: @project, status_id: 1, estimated_hours: 10.0)
      update_issue_columns(issue, created_on: CREATED)
      issue.reload.init_journal(User.find(2))
      issue.status_id = 2
      issue.save!
      evm = CalculateEv.new(User.current.time_to_date(Time.current), [issue.reload])

      assert_equal 1.0, evm.cumulative[Date.new(2026, 1, 2)]
      assert_equal 6.0, evm.today_value
    end
  end

  private

  def ev(basis_date)
    CalculateEv.new(basis_date, [@issue1.reload])
  end
end
