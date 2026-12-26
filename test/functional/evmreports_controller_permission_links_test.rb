require File.expand_path("evm_functional_test_helper", __dir__)

# Those who can only view the reports get the list and each report; creating, editing and deleting
# one needs the permission to edit reports (as with the baselines).
class EvmreportsControllerPermissionLinksTest < Redmine::ControllerTest
  tests EvmreportsController
  include EvmFunctionalTestSupport
  include EvmReportTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
    @baseline = create_baseline("baseline", Time.utc(2026, 1, 1),
                                [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])
    @report = create_report(Date.new(2026, 1, 8), "report of the 8th")
  end

  def test_who_can_edit_reports_can_view_them_without_the_other_permission
    Role.find(1).remove_permission!(:view_project_evmreports)

    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_select "td.buttons a.icon-zoom-in", 1
    assert_select "td.buttons a.icon-edit", 1
    assert_select "td.buttons a.icon-del", 1
  end

  def test_who_can_only_view_reports_gets_the_list_and_the_show_links
    Role.find(1).remove_permission!(:manage_project_evmreports)

    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_select "td.buttons a.icon-zoom-in", 1
    assert_select "td.buttons a.icon-edit", 0
    assert_select "td.buttons a.icon-del", 0
    get :show, params: { project_id: @project.id, id: @report.id }
    assert_response :success
  end

  def test_who_can_only_view_reports_cannot_change_them
    Role.find(1).remove_permission!(:manage_project_evmreports)
    one = { project_id: @project.id, id: @report.id }

    get :new, params: new_report_params
    assert_response :forbidden
    get :edit, params: one
    assert_response :forbidden
    patch :update, params: one.merge(project_evmreport: { report_text: "changed" })
    assert_response :forbidden
    assert_no_difference "ProjectEvmreport.count" do
      post :create, params: { project_id: @project.id, project_evmreport: report_params(Date.new(2026, 1, 9)) }
      assert_response :forbidden
      delete :destroy, params: one
      assert_response :forbidden
    end
    assert_equal "report of the 8th", @report.reload.report_text
  end
end
