require File.expand_path("evm_functional_test_helper", __dir__)

# Functional tests of EvmreportsController (EVM report list / new / show /
# edit / create / update / destroy).
class EvmreportsControllerTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport
  include EvmReportTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
    @baseline = create_baseline("baseline", Time.utc(2026, 1, 1),
                                [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])
    @earlier = create_report(Date.new(2026, 1, 2), "report of the 2nd")
    @previous = create_report(Date.new(2026, 1, 5), "report of the 5th")
    @same_day = create_report(Date.new(2026, 1, 8), "report of the 8th")
  end

  def test_index_lists_the_reports_newest_status_date_first
    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_equal [@same_day.id, @previous.id, @earlier.id], controller_ivar(:evm_report).map(&:id)
  end

  def test_index_links_have_icons
    get :index, params: { project_id: @project.id }

    assert_link_icon I18n.t(:label_nav_main), "projects"
    assert_select "td.buttons a.icon", 9
    assert_select "td.buttons a.icon use[href$=?]", "#icon--zoom-in", 3
    assert_select "td.buttons a.icon use[href$=?]", "#icon--edit", 3
    assert_select "td.buttons a.icon use[href$=?]", "#icon--del", 3
  end

  def test_show_and_edit_have_the_back_link_with_an_icon
    get :show, params: { project_id: @project.id, id: @same_day.id }
    assert_link_icon back_label(:label_nav_report_list), "arrow-narrow-left"
    get :edit, params: { project_id: @project.id, id: @same_day.id }
    assert_link_icon back_label(:label_nav_report_list), "arrow-narrow-left"
  end

  # ---- new ---------------------------------------------------------------

  def test_new_starts_from_the_text_of_the_latest_earlier_report
    get :new, params: new_report_params.merge(status_date: "2026-01-06")

    assert_equal "report of the 5th", controller_ivar(:evm_report).report_text
    assert_equal @previous, controller_ivar(:evm_report_prev)
    assert_equal @baseline, controller_ivar(:evmbaseline)
  end

  def test_new_of_a_date_with_a_report_starts_from_its_text
    get :new, params: new_report_params

    assert_equal "report of the 8th", controller_ivar(:evm_report).report_text
    assert_equal @previous, controller_ivar(:evm_report_prev)
    assert_equal @baseline, controller_ivar(:evmbaseline)
  end

  def test_new_without_an_earlier_report_starts_with_an_empty_text
    get :new, params: new_report_params.merge(status_date: "2026-01-01")

    assert_response :success
    assert_nil controller_ivar(:evm_report).report_text
    assert controller_ivar(:evm_report_prev).new_record?
  end

  # ---- show / edit -------------------------------------------------------

  def test_show
    get :show, params: { project_id: @project.id, id: @same_day.id }

    assert_response :success
    assert_equal @same_day, controller_ivar(:evm_report)
    assert_equal @previous, controller_ivar(:evm_report_prev)
    assert_equal @baseline, controller_ivar(:evmbaseline)
  end

  def test_edit
    get :edit, params: { project_id: @project.id, id: @same_day.id }

    assert_response :success
    assert_equal @same_day, controller_ivar(:evm_report)
    assert_equal @previous, controller_ivar(:evm_report_prev)
  end

  def test_edit_can_edit_the_text_and_sends_it_to_the_update
    get :edit, params: { project_id: @project.id, id: @same_day.id }

    assert_select "textarea.wiki-edit[autofocus]:not([readonly])"
    assert_select "form.edit_project_evmreport[action=?]", "/projects/#{@project.id}/evmreports/#{@same_day.id}"
  end

  # ---- create ------------------------------------------------------------

  def test_create_saves_the_report_for_the_current_user
    assert_difference "ProjectEvmreport.count", 1 do
      post :create, params: { project_id: @project.id, project_evmreport: report_params(Date.new(2026, 1, 9)) }
    end

    assert_redirected_to "/projects/#{@project.id}/evmreports"
    assert_equal I18n.t(:notice_successful_create), flash[:notice]
    report = ProjectEvmreport.find_by!(status_date: Date.new(2026, 1, 9))
    assert_equal [2, 2], [report.update_user_id, report.author_id]
    assert_equal [@project.id, @baseline.id, "new text"], [report.project_id, report.baseline_id, report.report_text]
    assert_equal [7.5, 4.0, 2.5, 2.0, -1.5, 0.5],
                 [report.evm_bac, report.evm_pv, report.evm_ev, report.evm_ac, report.evm_sv, report.evm_cv]
    assert_equal "hour", report.evm_unit, "the unit of the setting, when the form does not say it"
    assert_in_delta Time.now.utc, report.created_on, 60
    assert_in_delta Time.now.utc, report.updated_on, 60
  end

  def test_create_replaces_the_report_of_the_same_status_date
    post :create, params: { project_id: @project.id, project_evmreport: report_params(Date.new(2026, 1, 8)) }

    assert_nil ProjectEvmreport.find_by(id: @same_day.id)
    assert_equal 1, ProjectEvmreport.where(project_id: @project.id, status_date: Date.new(2026, 1, 8)).count
    assert_equal 3, ProjectEvmreport.where(project_id: @project.id).count
  end

  def test_create_without_a_text_shows_the_form_again_with_the_error_and_saves_nothing
    assert_no_difference "ProjectEvmreport.count" do
      post :create, params: { project_id: @project.id,
                              project_evmreport: report_params(Date.new(2026, 1, 9)).merge(report_text: "") }
    end

    assert_response :success
    assert_select "form#new_project_evmreport"
    assert_select "div#errorExplanation"
    assert_empty flash
    assert_equal @baseline, controller_ivar(:evmbaseline)
    assert_equal @same_day, controller_ivar(:evm_report_prev)
  end

  def test_a_failed_create_keeps_the_report_of_the_same_status_date
    post :create, params: { project_id: @project.id,
                            project_evmreport: report_params(Date.new(2026, 1, 8)).merge(report_text: "") }

    assert_not_nil ProjectEvmreport.find_by(id: @same_day.id)
  end

  # The new report is not kept beside the old one of its date when that one cannot be deleted.
  def test_create_saves_nothing_when_the_report_of_the_same_date_cannot_be_deleted
    @controller.define_singleton_method(:delete_same_date_reports) do |_report|
      raise ActiveRecord::StatementInvalid, "cannot delete"
    end

    assert_no_difference "ProjectEvmreport.count" do
      assert_raises ActiveRecord::StatementInvalid do
        post :create, params: { project_id: @project.id, project_evmreport: report_params(Date.new(2026, 1, 8)) }
      end
    end
    assert_not_nil ProjectEvmreport.find_by(id: @same_day.id)
  end

  # ---- update ------------------------------------------------------------

  def test_update_changes_the_report_and_records_the_user
    patch :update, params: { project_id: @project.id, id: @same_day.id,
                             project_evmreport: { report_text: "updated text", evm_bac: 9.5 } }

    assert_redirected_to "/projects/#{@project.id}/evmreports"
    assert_equal I18n.t(:notice_successful_update), flash[:notice]
    @same_day.reload
    assert_equal ["updated text", 9.5, 2], [@same_day.report_text, @same_day.evm_bac, @same_day.update_user_id]
    assert_in_delta Time.now.utc, @same_day.updated_on, 60
  end

  def test_update_without_a_text_shows_the_form_again_with_the_error_and_changes_nothing
    patch :update, params: { project_id: @project.id, id: @same_day.id, project_evmreport: { report_text: "" } }

    assert_response :success
    assert_select "form.edit_project_evmreport"
    assert_select "div#errorExplanation"
    assert_empty flash
    assert_equal "report of the 8th", @same_day.reload.report_text
  end

  # ---- destroy -----------------------------------------------------------

  def test_destroy
    assert_difference "ProjectEvmreport.count", -1 do
      delete :destroy, params: { project_id: @project.id, id: @same_day.id }
    end

    assert_redirected_to "/projects/#{@project.id}/evmreports"
    assert_equal I18n.t(:notice_successful_delete), flash[:notice]
  end

  # ---- access control ----------------------------------------------------

  def test_without_the_report_permission_everything_is_denied
    Role.find(1).remove_permission!(:view_project_evmreports, :manage_project_evmreports)

    get :index, params: { project_id: @project.id }
    assert_response :forbidden
    assert_no_difference "ProjectEvmreport.count" do
      delete :destroy, params: { project_id: @project.id, id: @same_day.id }
    end
    assert_response :forbidden
  end

  def test_new_leaves_a_status_date_out_of_the_range_empty
    get :new, params: new_report_params.merge(status_date: "9999-12-31")

    assert_response :success
    assert_nil controller_ivar(:evm_report).status_date
  end
end
