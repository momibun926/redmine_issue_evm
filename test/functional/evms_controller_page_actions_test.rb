require File.expand_path("evm_functional_test_helper", __dir__)

# The actions at the top right of the main EVM page: the report (a button and
# the list), and the common setting. Every link is shown only to those who have
# its permission; the links to the other pages moved into the page (the plan
# overview and the status sections; the baselines are in the baseline variance
# band).
class EvmsControllerPageActionsTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_the_report_button_and_the_list
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-page-actions a.evm-primary-button[href*=?]", "evmreports/new",
                  text: I18n.t(:label_nav_report)
    assert_select ".evm-page-actions a[href*=?]", "status_date=2026-01-08"
    assert_select ".evm-page-actions a:not(.evm-primary-button)", text: I18n.t(:label_nav_report_list)
  end

  def test_the_link_to_the_common_setting
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-page-actions a.icon-settings[href*=?]", "evmsettings", text: /#{I18n.t(:label_nav_evm_setting)}/
    assert_select ".evm-page-actions details", 0
  end

  def test_the_baselines_are_not_at_the_top_right
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-page-actions a[href*=?]", "evmbaselines", 0
  end

  def test_the_links_to_the_other_pages_are_not_at_the_top_right
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    %w[evmversions evmassignees evmparentissues evmtrackers evmincompletes evmoverruns evmexcludes].each do |controller|
      assert_select "div.contextual a[href*=?]", controller, 0
    end
  end

  def test_without_the_permission_of_reports_there_are_no_report_links
    Role.find(1).remove_permission!(:view_project_evmreports, :manage_project_evmreports)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-page-actions a[href*=?]", "evmreports", 0
  end

  def test_who_can_only_view_reports_gets_the_list_but_not_the_button
    Role.find(1).remove_permission!(:manage_project_evmreports)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-13" }

    assert_select ".evm-page-actions a[href*=?]", "evmreports", 1
    assert_select ".evm-page-actions a[href*=?]", "evmreports/new", 0
  end

  def test_without_the_permission_of_the_setting_there_is_no_link_to_it
    Role.find(1).remove_permission!(:manage_evmsettings)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_response :success
    assert_select ".evm-page-actions a[href*=?]", "evmsettings", 0
  end
end
