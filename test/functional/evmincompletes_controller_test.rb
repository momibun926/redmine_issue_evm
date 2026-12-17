require File.expand_path("evm_functional_test_helper", __dir__)

# Functional tests of EvmincompletesController#index: the issues whose due
# date is on or before the basis date but that are not finished. It was a
# tab of the main page.
#
# The scenario project (see EvmFunctionalTestSupport):
#   issue 1  2026-01-05 .. 2026-01-09, open
#   issue 2  2026-01-12 .. 2026-01-16, closed on 2026-01-14
class EvmincompletesControllerTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_lists_the_open_issues_due_on_or_before_the_basis_date
    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_response :success
    assert_equal [@issue1.id], controller_ivar(:incomplete_issues).map(&:id)
    assert_equal Date.new(2026, 1, 20), controller_ivar(:basis_date)
  end

  def test_the_oldest_due_date_comes_first
    later = create_scenario_issue(@project, "Later", [Date.new(2026, 1, 6), Date.new(2026, 1, 15)], 5)
    earlier = create_scenario_issue(@project, "Earlier", [Date.new(2026, 1, 5), Date.new(2026, 1, 7)], 5)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_equal [earlier.id, @issue1.id, later.id], controller_ivar(:incomplete_issues).map(&:id)
  end

  def test_an_issue_due_on_the_basis_date_is_listed_but_not_overdue
    get :index, params: { project_id: @project.id, basis_date: "2026-01-09" }

    assert_equal [@issue1.id], controller_ivar(:incomplete_issues).map(&:id)
    assert_equal 0, controller_ivar(:overdue_count)
  end

  def test_the_heading_has_the_count_of_the_overdue_issues
    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_equal 1, controller_ivar(:overdue_count)
    assert_select "h3 span.evm-overdue-count", text: I18n.t(:label_overdue_count, count: 1)
  end

  def test_every_row_holds_the_ten_cells_of_the_issue_list
    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    rows = css_select("table.issue tbody tr")
    assert_equal 1, rows.size
    # a row that closes at once leaves its cells in a row without the classes
    assert_includes rows.first["class"].to_s.split, "issue"
    assert_equal 10, rows.first.css("td").size
  end

  def test_the_rows_are_striped
    create_scenario_issue(@project, "Earlier", [Date.new(2026, 1, 5), Date.new(2026, 1, 7)], 5)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_select "table.issue tbody tr.issue.odd", 1
    assert_select "table.issue tbody tr.issue.even", 1
  end

  def test_without_incomplete_issues_it_says_there_is_no_data
    get :index, params: { project_id: @project.id, basis_date: "2026-01-02" }

    assert_response :success
    assert_empty controller_ivar(:incomplete_issues)
    assert_select "p.nodata", 1
  end

  def test_without_a_basis_date_it_is_today
    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_equal User.current.time_to_date(Time.current), controller_ivar(:basis_date)
  end

  def test_back_goes_to_the_main_page_with_the_basis_date_and_the_baseline
    get :index, params: { project_id: @project.id, basis_date: "2026-01-20", baseline_id: "5" }

    assert_select "a.icon-arrow-narrow-left[href=?]",
                  "/projects/#{@project.to_param}/evms?basis_date=2026-01-20&evmbaseline_id=5"
  end

  def test_back_does_not_carry_the_old_option_not_to_use_the_baseline
    get :index, params: { project_id: @project.id, basis_date: "2026-01-20", no_use_baseline: "true" }

    assert_select "a.icon-arrow-narrow-left[href=?]", "/projects/#{@project.to_param}/evms?basis_date=2026-01-20"
  end

  def test_the_page_is_wrapped_to_scope_the_plugin_css
    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_select "#content > div.evm-page"
  end

  def test_a_user_who_is_not_a_member_is_denied
    @request.session[:user_id] = 3

    get :index, params: { project_id: @project.id }

    assert_response :forbidden
  end

  def test_without_the_view_permission_it_is_denied
    Role.find(1).remove_permission!(:view_evms)

    get :index, params: { project_id: @project.id }

    assert_response :forbidden
  end
end
