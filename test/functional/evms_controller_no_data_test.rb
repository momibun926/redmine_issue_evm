require File.expand_path("evm_functional_test_helper", __dir__)

# The main EVM page when no issue is in the calculation (none has a start
# date and a due date): the way to the setting and to the issues left out.
class EvmsControllerNoDataTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
    # no issue of the project has dates any more
    Issue.where(project_id: @project.id).find_each do |issue|
      update_issue_columns(issue, start_date: nil, due_date: nil, fixed_version_id: nil)
    end
  end

  def test_it_says_there_is_no_data_and_why
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_response :success
    assert controller_ivar(:no_data)
    assert_select "#content p.nodata", text: I18n.t(:label_no_data)
    assert_select "#content p.evm-no-data-hint", text: I18n.t(:text_no_evm_issues)
  end

  def test_it_links_to_the_issues_left_out
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-links a[href^=?]", "/projects/#{@project.to_param}/evmexcludes?",
                  text: /#{I18n.t(:label_nav_exclude)}/
  end

  def test_the_link_to_the_issues_left_out_keeps_the_status_date
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-links a[href*=?]", "basis_date=2026-01-08"
  end

  def test_it_links_to_the_setting_but_not_to_the_reports
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-page-actions a[href*=?][href*=?]", "evmsettings", "back_url="
    assert_select ".evm-page-actions a[href*=?]", "evmreports", 0
  end

  def test_it_links_to_the_history_of_the_baselines_at_the_top_right
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-page-actions a.icon-list[href^=?][href*=?]",
                  "/projects/#{@project.to_param}/evmbaselines?", "back_url=",
                  text: /#{I18n.t(:label_nav_baseline_history)}/
  end

  def test_without_the_permission_of_the_setting_there_is_no_link_to_it
    Role.find(1).remove_permission!(:manage_evmsettings)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-page-actions a[href*=?]", "evmsettings", 0
  end

  def test_there_are_no_sections_without_data
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-section", 0
  end
end
