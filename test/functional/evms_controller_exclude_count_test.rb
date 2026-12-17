require File.expand_path("evm_functional_test_helper", __dir__)

# The link to the issues excluded from the calculation of EVM, on the main
# page, has their count at the right, as the links to the breakdown pages, so
# that it is seen on the main page whether there are any.
class EvmsControllerExcludeCountTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_the_count_is_zero_when_every_issue_is_a_target
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_equal "0", exclude_link_count
  end

  def test_the_count_of_the_issues_without_dates
    create_scenario_issue(@project, "No dates", [nil, nil], 5)
    create_scenario_issue(@project, "No due date", [Date.new(2026, 1, 5), nil], 5)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_equal "2", exclude_link_count
  end

  private

  def exclude_link_count
    link = css_select(".evm-section-plan .evm-links a[href*='evmexcludes']").sole
    assert_match(/#{I18n.t(:label_nav_exclude)}/, link.text)
    link.at_css("span.evm-count").text
  end
end
