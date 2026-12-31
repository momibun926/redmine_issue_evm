require File.expand_path("evm_functional_test_helper", __dir__)

# The columns of the issue lists, which are the same on every page with a list:
# here on the page of the excluded issues, the incomplete issues and the parent
# issues with estimated time.
#
# The scenario project (see EvmFunctionalTestSupport):
#   issue 1  2026-01-05 .. 2026-01-09, 40h, 50% done on 01-07, 16h spent
#   issue 2  2026-01-12 .. 2026-01-16, 20h, closed on 2026-01-14, 4h spent
class EvmIssueListColumnsTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport

  tests EvmexcludesController

  def setup
    sign_in_as_project_member
    create_evm_setting
    @excluded = create_scenario_issue(@project, "No dates", [nil, nil], 8, done_ratio: 0)
    record_change(@excluded, { done_ratio: 50 }, Time.utc(2026, 1, 8, 3))
    create_time_entry(@excluded, Date.new(2026, 1, 8), 3)
    create_time_entry(@excluded, Date.new(2026, 1, 21), 5) # after the basis date
  end

  def test_the_columns_in_order
    request_excludes

    headers = css_select("table.issue thead th").map { |th| th.text.strip }
    expected = ["", "#"] +
               %i[field_project label_parent_mark field_parent_issue label_version field_subject
                  field_assigned_to field_status field_start_date field_due_date field_estimated_hours
                  label_ev_until_basis_date label_spent_until_basis_date].map { |key| I18n.t(key) } + [""]
    assert_equal expected, headers
  end

  def test_the_columns_have_their_widths_and_a_long_subject_its_tooltip
    subject = "A long subject " * 10
    @excluded.update_columns(subject: subject.strip) # rubocop:disable Rails/SkipsModelValidations

    request_excludes

    assert_equal css_select("table.issue thead th").size, css_select("table.issue colgroup col[class^=evm-col-]").size
    assert_select "tr#issue-#{@excluded.id} td.evm-ellipsis.evm-issue-subject[title=?]", subject.strip, text: subject.strip
    assert_select "tr#issue-#{@excluded.id} td.evm-ellipsis:not([title])", { count: 1 }, "no version, no tooltip"
  end

  def test_an_excluded_issue_has_its_ev_and_ac_until_the_basis_date
    request_excludes

    assert_select "tr#issue-#{@excluded.id} td.evm-earned-hours", text: "4.0"
    assert_select "tr#issue-#{@excluded.id} td.evm-spent-hours", text: "3.0"
    assert_select ".evm-spent-total-note", 0
  end

  def test_the_parent_issue_of_a_child_is_a_link
    child = create_scenario_issue(@project, "Child without dates", [nil, nil], 1, parent_issue_id: @excluded.id)

    request_excludes

    assert_select "tr#issue-#{child.id} td.evm-parent-id a[href=?]", "/issues/#{@excluded.id}", text: @excluded.id.to_s
  end

  def test_the_excluded_issues_have_no_parent_mark_and_are_in_the_order_of_their_numbers
    create_scenario_issue(@project, "Child without dates", [nil, nil], 1, parent_issue_id: @excluded.id)

    request_excludes

    assert_select "td.evm-parent-mark span", 0
    ids = css_select("table.issue tbody tr").map { |row| row["id"].delete_prefix("issue-").to_i }
    assert_equal ids.sort, ids
  end

  def test_without_the_permission_to_view_spent_time_the_ac_is_not_shown
    Role.find(1).remove_permission!(:view_time_entries)

    request_excludes

    assert_select "tr#issue-#{@excluded.id} td.evm-spent-hours", text: "N/A"
    assert_select "tr#issue-#{@excluded.id} td.evm-earned-hours", text: "4.0"
  end

  def test_a_user_who_views_only_their_own_spent_time_sees_the_total_with_a_note
    Role.find(1).update!(time_entries_visibility: "own")
    TimeEntry.where(issue_id: @excluded.id).update_all(user_id: 3) # rubocop:disable Rails/SkipsModelValidations

    request_excludes

    assert_select "tr#issue-#{@excluded.id} td.evm-spent-hours", text: "3.0"
    assert_select ".evm-spent-total-note", text: I18n.t(:text_spent_hours_of_all_users)
  end

  private

  def request_excludes
    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_response :success
  end
end
