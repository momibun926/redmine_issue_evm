require File.expand_path("evm_functional_test_helper", __dir__)

# Functional tests of EvmincompletesController#index: the issues not started
# or not finished on the basis date, the two rows of the card of SV
# (EvmHiddenRisks): due before the basis date and not finished, and past the
# start date but not started.
#
# The scenario project (see EvmFunctionalTestSupport):
#   issue 1  2026-01-05 .. 2026-01-09, 40h, open (New)
#   issue 2  2026-01-12 .. 2026-01-16, 20h, closed on 2026-01-14
class EvmincompletesControllerTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_lists_the_overdue_issues_and_the_issues_not_started
    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_response :success
    assert_equal({ overdue: [@issue1.id], not_started: [] }, listed_risk_issue_ids)
    assert_equal Date.new(2026, 1, 20), controller_ivar(:basis_date)
    assert_select "#evm-risk-overdue table.issue tbody tr", 1
    assert_select "#evm-risk-not_started p.nodata", 1
  end

  # With a baseline its dates are those judged, so an issue without dates now is listed too.
  def test_an_issue_of_the_baseline_without_dates_is_listed
    create_baseline("Plan", Time.utc(2026, 1, 1), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])
    update_issue_columns(@issue1, start_date: nil, due_date: nil)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_equal [@issue1.id], listed_risk_issue_ids[:overdue]
  end

  def test_a_baseline_is_not_found_by_a_list_or_a_hash
    baseline = create_baseline("Plan", Time.utc(2026, 1, 1),
                               [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])

    [[baseline.id], { "0" => baseline.id }].each do |id|
      get :index, params: { project_id: @project.id, baseline_id: id }

      assert_response :not_found, id.inspect
    end
  end

  def test_an_issue_past_its_start_date_and_still_new_is_not_started
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_equal({ overdue: [], not_started: [@issue1.id] }, listed_risk_issue_ids)
  end

  # Not overdue yet; and the page lists what the card counts.
  def test_an_issue_due_on_the_basis_date_is_not_listed_as_overdue
    get :index, params: { project_id: @project.id, basis_date: "2026-01-09" }

    assert_equal [], listed_risk_issue_ids[:overdue]
  end

  def test_a_parent_issue_is_not_listed
    parent = create_parent_with_child("Parent", 10)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_not_includes listed_risk_issue_ids.values.flatten, parent.id
    assert_equal 1, listed_risk_issue_ids[:not_started].size
  end

  def test_the_oldest_due_date_comes_first
    later = create_scenario_issue(@project, "Later", [Date.new(2026, 1, 6), Date.new(2026, 1, 15)], 5)
    earlier = create_scenario_issue(@project, "Earlier", [Date.new(2026, 1, 5), Date.new(2026, 1, 7)], 5)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_equal [earlier.id, @issue1.id, later.id], listed_risk_issue_ids[:overdue]
  end

  # The page counts the issues as the card of SV of the main page does.
  def test_the_counts_of_the_lists_are_those_of_the_rows_of_the_card
    create_scenario_issue(@project, "Earlier", [Date.new(2026, 1, 5), Date.new(2026, 1, 7)], 5)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    risks = controller_ivar(:hidden_risks)
    assert_equal [risks.overdue.count, risks.not_started.count], listed_risk_issue_ids.values.map(&:size)
    assert_select "#evm-risk-overdue h4 .evm-count-late", text: I18n.t(:label_risk_count, count: 2)
    assert_select "#evm-risk-not_started h4 .evm-count", text: I18n.t(:label_risk_count, count: 0)
  end

  # With a baseline, its plan judges the issues (issue 1 due 01-16 there), and the page names it.
  def test_the_plan_of_the_baseline_judges_the_issues
    baseline = create_baseline("Plan", Time.utc(2026, 1, 1),
                               [[@issue1, Date.new(2026, 1, 12), Date.new(2026, 1, 16), 40.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-13", baseline_id: baseline.id }

    assert_equal({ overdue: [], not_started: [@issue1.id] }, listed_risk_issue_ids)
    assert_select ".evm-basis-baseline strong", text: "Plan"
  end

  # An issue without a due date is due on the date of its version, and the baseline holds that date.
  # When the date of the version has moved, the column shows both dates, as the page of the differences.
  def test_the_due_date_of_an_issue_that_is_due_with_its_version
    update_issue_columns(@issue1, due_date: nil)
    create_baseline("Plan", Time.utc(2026, 1, 1), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 16), 40.0]])

    assert_equal "", due_date_cell_of_issue1
    @issue1.fixed_version.update!(effective_date: Date.new(2026, 1, 23))
    assert_equal "2026-01-16 -> 2026-01-23", due_date_cell_of_issue1
  end

  # Issue 1 is overdue, but it was added after the baseline.
  def test_an_issue_that_is_not_in_the_baseline_is_not_listed
    create_baseline("Plan", Time.utc(2026, 1, 1), [[@issue2, Date.new(2026, 1, 12), Date.new(2026, 1, 16), 20.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_equal({ overdue: [], not_started: [] }, listed_risk_issue_ids)
  end

  # As the main page: the latest baseline when none is given.
  def test_without_a_baseline_in_the_request_the_latest_is_used
    create_baseline("Old", Time.utc(2026, 1, 1), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])
    latest = create_baseline("Latest", Time.utc(2026, 1, 2),
                             [[@issue1, Date.new(2026, 1, 12), Date.new(2026, 1, 16), 40.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-13" }

    assert_equal latest.id, controller_ivar(:cfg_param)[:baseline_id]
    assert_equal [@issue1.id], listed_risk_issue_ids[:not_started]
  end

  def test_without_baselines_the_page_says_none
    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_select ".evm-basis-date strong", text: ApplicationController.helpers.format_date(Date.new(2026, 1, 20))
    assert_select ".evm-basis-baseline strong", text: I18n.t(:label_baseline_none)
  end

  def test_a_baseline_of_another_project_is_not_found
    other = create_baseline("Other", Time.utc(2026, 1, 1), [], Project.find(2))

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20", baseline_id: other.id }

    assert_response :not_found
  end

  def test_every_row_holds_the_cells_of_the_issue_list
    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    rows = css_select("#evm-risk-overdue table.issue tbody tr")
    assert_equal 1, rows.size
    assert_includes rows.first["class"].to_s.split, "issue"
    # the thirteen columns, the check box at the left and the button of the context menu at the right
    assert_equal 15, rows.first.css("td").size
  end

  def test_without_a_basis_date_it_is_today
    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_equal User.current.time_to_date(Time.current), controller_ivar(:basis_date)
  end

  def test_back_goes_to_the_main_page_with_the_basis_date_and_the_baseline
    baseline = create_baseline("Plan", Time.utc(2026, 1, 1), [])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20", baseline_id: baseline.id }

    assert_select "a.icon-arrow-narrow-left[href=?]",
                  "/projects/#{@project.to_param}/evms?basis_date=2026-01-20&evmbaseline_id=#{baseline.id}"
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

  private

  # The text of the column of the due date of issue 1, on 2026-01-20
  def due_date_cell_of_issue1
    with_settings(date_format: "%Y-%m-%d") do
      get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }
    end
    index = css_select("table.evm-issue-list thead th").map { |th| th.text.strip }.index(I18n.t(:field_due_date))
    css_select("tr#issue-#{@issue1.id} td")[index].text.strip
  end
end
