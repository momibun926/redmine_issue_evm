require File.expand_path("evm_functional_test_helper", __dir__)

# What the report pages accept from a request that was not made by the pages themselves: the
# baseline has to be one of the project, the values have to be numbers and the status date a date.
class EvmreportsControllerInputCheckTest < Redmine::ControllerTest
  tests EvmreportsController
  include EvmFunctionalTestSupport
  include EvmReportTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
    plan = [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]]
    @baseline = create_baseline("baseline", Time.utc(2026, 1, 1), plan)
    @other = create_baseline("secret plan", Time.utc(2026, 1, 1), plan, create_private_project)
    @earlier = create_report(Date.new(2026, 1, 5), "report of the 5th")
    @report = create_report(Date.new(2026, 1, 8), "report of the 8th")
  end

  # ---- setting ------------------------------------------------------------

  def test_the_pages_of_a_report_lead_to_the_setting_when_there_is_none
    Evmsetting.where(project_id: @project.id).delete_all

    [[:new, new_report_params], [:show, { project_id: @project.id, id: @report.id }],
     [:edit, { project_id: @project.id, id: @report.id }]].each do |action, params|
      get action, params: params

      assert_redirected_to "/projects/#{@project.to_param}/evmsettings/new", action.to_s
    end
  end

  # ---- baseline ----------------------------------------------------------

  def test_new_does_not_find_a_baseline_of_another_project
    get :new, params: new_report_params.merge(baseline_id: @other.id)

    assert_response :not_found
    assert_not_includes response.body, "secret plan"
  end

  def test_new_does_not_find_a_baseline_by_a_list_or_a_hash
    [[@baseline.id], { "0" => @baseline.id }].each do |id|
      get :new, params: new_report_params.merge(baseline_id: id)

      assert_response :not_found, id.inspect
    end
  end

  def test_create_and_update_do_not_take_a_baseline_of_another_project
    assert_no_difference "ProjectEvmreport.count" do
      post_report(baseline_id: @other.id)
    end
    assert_response :not_found

    patch_report(baseline_id: @other.id, report_text: "changed")
    assert_response :not_found
    assert_equal [@baseline.id, "report of the 8th"], [@report.reload.baseline_id, @report.report_text]
  end

  def test_a_report_without_a_baseline_is_accepted
    get :new, params: new_report_params.merge(baseline_id: "")
    assert_response :success

    assert_difference "ProjectEvmreport.count", 1 do
      post_report(baseline_id: "")
    end
  end

  # A report saved before the check, or whose baseline was deleted, can still be shown and edited.
  def test_a_report_that_holds_another_baseline_already_shows_no_name_and_can_be_saved
    [@other.id, 0].each do |baseline_id|
      @report.update!(baseline_id: baseline_id)

      assert_no_baseline_name(:show)
      assert_no_baseline_name(:edit)

      patch_report(baseline_id: baseline_id, report_text: "changed #{baseline_id}")
      assert_equal "changed #{baseline_id}", @report.reload.report_text
    end
  end

  # ---- values and status date --------------------------------------------

  def test_new_leaves_a_value_empty_that_is_not_given
    get :new, params: new_report_params.except(:bac)

    assert_response :success
    assert_nil controller_ivar(:evm_report).evm_bac
    assert_select "input#project_evmreport_evm_bac:not([value])"
    assert_select "input#project_evmreport_evm_pv[value]"
  end

  def test_a_value_that_is_not_a_finite_number_is_an_error
    %w[NaN Infinity 1e999 abc].each do |value|
      assert_no_difference "ProjectEvmreport.count" do
        post_report(evm_pv: value)
      end
      assert_response :success
      assert_select "div#errorExplanation li", 1

      patch_report(evm_pv: value)
      assert_select "div#errorExplanation li", 1
    end
  end

  def test_new_leaves_a_value_empty_that_is_not_a_number
    ["abc", "1e999", ["1"]].each do |value|
      get :new, params: new_report_params.merge(bac: value)

      assert_response :success, value.inspect
      assert_select "input#project_evmreport_evm_bac" do |fields|
        assert_predicate fields.first["value"].to_s, :empty?, value.inspect
      end
    end
  end

  def test_update_keeps_the_status_date
    date = @report.status_date

    patch_report(status_date: date + 1, report_text: "Changed")

    assert_equal [date, "Changed"], @report.reload.values_at(:status_date, :report_text)
  end

  def test_a_unit_that_is_not_known_is_an_error
    assert_no_difference "ProjectEvmreport.count" do
      post_report(evm_unit: "week")
    end
    assert_response :success
    assert_select "div#errorExplanation li", 1
  end

  def test_new_leaves_a_status_date_empty_that_is_a_list_or_a_hash
    [["2026-01-09"], { "0" => "2026-01-09" }].each do |date|
      get :new, params: new_report_params.merge(status_date: date)

      assert_response :success, date.inspect
      assert_nil controller_ivar(:evm_report).status_date
    end
  end

  def test_a_status_date_that_is_not_a_date_is_an_error
    ["", "2026-02-31", "x"].each do |date|
      get :new, params: new_report_params.merge(status_date: date)
      assert_response :success

      assert_no_difference "ProjectEvmreport.count" do
        post_report(status_date: date)
      end
      assert_response :success
      assert_select "div#errorExplanation li", 1
    end
  end

  private

  def assert_no_baseline_name(action)
    get action, params: { project_id: @project.id, id: @report.id }

    assert_response :success
    if action == :show
      assert_select "dd.evm-baseline-name", "-"
    else
      assert_select "input#baseline_subject[value=?]", ""
    end
  end

  def post_report(attributes)
    post :create, params: { project_id: @project.id,
                            project_evmreport: report_params(Date.new(2026, 1, 9)).merge(attributes) }
  end

  def patch_report(attributes)
    patch :update, params: { project_id: @project.id, id: @report.id, project_evmreport: attributes }
  end
end
