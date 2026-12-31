require File.expand_path("evm_functional_test_helper", __dir__)

# A table that can be wider than a narrow screen is in a frame that scrolls sideways
# (Redmine's .autoscroll): Redmine hides what runs out of the page.
class EvmNarrowScreensTest < Redmine::ControllerTest
  tests EvmbaselinesController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
    create_baseline("Plan", Time.utc(2026, 1, 1), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])
  end

  def test_the_list_of_the_baselines_scrolls_and_aligns_its_numbers
    get :index, params: { project_id: @project.id }

    assert_select ".autoscroll table.versions td.bac.evm-number", text: "40.0"
  end
end
