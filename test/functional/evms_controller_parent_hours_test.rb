require File.expand_path("evm_functional_test_helper", __dir__)

# The warning of the main page about the parent issues that hold estimated
# time: a parent issue is a heading for its children, so its hours should be
# on them. The hours are counted as they are (BAC, PV); the band tells it and
# leads to the issues.
class EvmsControllerParentHoursTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_there_is_no_warning_when_no_parent_holds_estimated_time
    create_parent_with_child("Heading", nil)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_response :success
    assert_select ".evm-section-plan .evm-band-warn", 0
  end

  def test_the_warning_has_the_count_and_the_hours_and_leads_to_the_issues
    create_parent_with_child("Parent", 6)
    create_parent_with_child("Another parent", 4)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    band = css_select(".evm-section-plan .evm-band-warn").sole
    assert_equal "alert", band["role"]
    assert_match(/#{Regexp.escape(I18n.t(:label_parent_hours_alert))}/, band.text)
    assert_match(/2 issue\(s\), 10 h in total/, band.text)
    link = band.at_css("a[href*='evmparenthours']")
    assert_match(/#{Regexp.escape(I18n.t(:label_parent_hours_show))}/, link.text)
    assert_includes link["href"], "basis_date=2026-01-08"
  end

  def test_the_hours_of_the_parent_are_counted_in_bac_as_they_are
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }
    bac_before = controller_ivar(:project_evm).bac

    create_parent_with_child("Parent", 6)
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_equal bac_before + 6 + 8, controller_ivar(:project_evm).bac
  end

  private

  def create_parent_with_child(subject, hours)
    parent = create_scenario_issue(@project, subject, [Date.new(2026, 1, 19), Date.new(2026, 1, 23)], hours)
    create_scenario_issue(@project, "#{subject} child", [Date.new(2026, 1, 19), Date.new(2026, 1, 20)], 8,
                          parent_issue_id: parent.id)
  end
end
