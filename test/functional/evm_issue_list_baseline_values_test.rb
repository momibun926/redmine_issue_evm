require File.expand_path("evm_functional_test_helper", __dir__)

# With a baseline, the lists of the incomplete and overrun issues show
# "baseline -> now" where the plan of the issue now differs from the baseline.
class EvmIssueListBaselineValuesTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport

  tests EvmincompletesController

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_the_values_that_differ_show_the_baseline_and_now
    baseline = create_baseline("Plan", Time.utc(2026, 1, 1),
                               [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 16), 32.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20", baseline_id: baseline.id }

    cells = css_select("tr#issue-#{@issue1.id} .baseline_diff").map(&:text)
    assert_equal 2, cells.size
    assert_match(/ -> /, cells.first)
    assert_equal "32.0 -> 40.0", cells.last
  end

  # The baseline holds the due date of the version for an issue without one.
  def test_the_due_date_of_the_version_in_the_baseline_is_not_a_difference
    update_issue_columns(@issue1, due_date: nil)
    baseline = create_baseline("Plan", Time.utc(2026, 1, 1),
                               [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 16), 40.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20", baseline_id: baseline.id }

    assert_select "tr#issue-#{@issue1.id}", 1
    assert_select "tr#issue-#{@issue1.id} .baseline_diff", 0
  end
end
