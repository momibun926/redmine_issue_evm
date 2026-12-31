require File.expand_path("evm_functional_test_helper", __dir__)

# A closed project: its EVM can be viewed, and nothing of it can be changed.
class EvmsClosedProjectTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
    @project.close
  end

  def test_the_main_page_is_shown_without_the_links_that_change_records
    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_select "table.evm-indicator-table"
    assert_select "div.evm-page-actions a.icon-list"
    assert_select "a[href*=?]", "/evmreports/new", 0
    assert_select "a[href*=?]", "/evmbaselines/new", 0
    assert_select "a[href*=?]", "/evmsettings", 0
  end

  def test_the_rest_api_answers
    with_settings(rest_api_enabled: "1") do
      get :index, params: { project_id: @project.id, format: "json", key: User.find(2).api_key }
    end

    assert_response :success
  end

  def test_without_the_permission_the_main_page_stays_closed
    Role.find(1).remove_permission!(:view_evms)

    get :index, params: { project_id: @project.id }

    assert_response :forbidden
  end

  # The setting cannot be made in a closed project, so there is nothing to calculate with.
  def test_a_project_closed_without_the_setting_cannot_make_one
    Evmsetting.where(project_id: @project.id).delete_all
    @controller = EvmsettingsController.new

    get :new, params: { project_id: @project.id }

    assert_response :forbidden
  end

  def test_the_baselines_can_be_viewed_and_not_changed
    baseline = create_baseline("Plan", Time.utc(2026, 1, 2), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40]])
    @controller = EvmbaselinesController.new

    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_select "a.icon-add, a.icon-edit, a.icon-del", 0

    get :show, params: { project_id: @project.id, id: baseline.id }

    assert_response :success

    assert_no_difference -> { Evmbaseline.count } do
      get :new, params: { project_id: @project.id }
      assert_response :forbidden
      post :create, params: { project_id: @project.id, evmbaseline: { subject: "Late" } }
      assert_response :forbidden
      delete :destroy, params: { project_id: @project.id, id: baseline.id }
      assert_response :forbidden
    end
  end

  # The activity page and the search read the records through this scope.
  def test_the_baselines_stay_visible_to_the_activity_page_and_the_search
    baseline = create_baseline("Plan", Time.utc(2026, 1, 2), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40]])

    assert_includes Evmbaseline.visible(User.find(2)), baseline
  end

  def test_the_reports_can_be_viewed_and_not_changed
    report = ProjectEvmreport.create!(project_id: @project.id, status_date: Date.new(2026, 1, 13),
                                      report_text: "On schedule", evm_unit: "hour")
    @controller = EvmreportsController.new

    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_select "a.icon-edit, a.icon-del", 0

    get :show, params: { project_id: @project.id, id: report.id }

    assert_response :success

    assert_no_difference -> { ProjectEvmreport.count } do
      get :new, params: { project_id: @project.id }
      assert_response :forbidden
      delete :destroy, params: { project_id: @project.id, id: report.id }
      assert_response :forbidden
    end
  end
end
