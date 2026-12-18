require File.expand_path("evm_functional_test_helper", __dir__)

# Functional tests of EvmparenthoursController#index: the issues that have
# children and estimated time of their own, which the main page warns of.
class EvmparenthoursControllerTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_lists_the_parent_issues_that_hold_estimated_time
    parent = create_parent_with_child("Parent", 6)
    create_parent_with_child("Heading", nil)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_response :success
    assert_equal [parent.id], controller_ivar(:parent_issues).map(&:id)
    assert_equal({ count: 1, hours: 6.0 }, controller_ivar(:parent_hours))
    assert_select "table.list tr#issue-#{parent.id}"
    assert_select "p strong", text: "1 issue(s), 6 h in total."
    assert_equal Date.new(2026, 1, 8), controller_ivar(:cfg_param)[:basis_date]
  end

  def test_says_that_there_is_nothing_when_no_parent_holds_estimated_time
    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_empty controller_ivar(:parent_issues)
    assert_select "p.nodata"
    assert_select "table.list", 0
  end

  def test_explains_what_to_do
    get :index, params: { project_id: @project.id }

    assert_select "p", text: I18n.t(:text_parent_hours_explanation)
  end

  def test_a_user_who_is_not_a_member_is_denied
    @request.session[:user_id] = 3

    get :index, params: { project_id: @project.id }

    assert_response :forbidden
  end

  def test_back_goes_to_the_main_page_and_is_named_after_it
    get :index, params: { project_id: @project.id }

    assert_select "a.icon-arrow-narrow-left[href^=?]", "/projects/#{@project.to_param}/evms"
    assert_link_icon back_label(:label_nav_main), "arrow-narrow-left"
  end

  private

  def create_parent_with_child(subject, hours)
    parent = create_scenario_issue(@project, subject, [Date.new(2026, 1, 19), Date.new(2026, 1, 23)], hours)
    create_scenario_issue(@project, "#{subject} child", [Date.new(2026, 1, 19), Date.new(2026, 1, 20)], 8,
                          parent_issue_id: parent.id)
    parent.reload
  end
end
