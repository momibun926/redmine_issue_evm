require File.expand_path("evm_functional_test_helper", __dir__)

# The page that shows a baseline: text to read, not the fields of the form. The description
# is formatted as the text of Redmine.
class EvmbaselinesShowPageTest < Redmine::ControllerTest
  tests EvmbaselinesController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    @baseline = create_baseline("baseline", Time.utc(2026, 1, 1),
                                [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])
    @baseline.update!(description: "h3. Reason\n\nThe *scope* grew. <script>alert(1)</script>")
  end

  def test_the_description_is_formatted_and_nothing_can_be_typed
    with_settings text_formatting: "textile" do
      get :show, params: { project_id: @project.id, id: @baseline.id }
    end

    assert_response :success
    assert_select ".evm-document h3", "baseline"
    assert_select ".evm-document .wiki h3", /Reason/
    assert_select ".evm-document .wiki strong", "scope"
    assert_select ".evm-document .wiki script", 0
    assert_select "#content input, #content textarea", 0
  end

  def test_the_values_of_the_baseline_are_shown
    get :show, params: { project_id: @project.id, id: @baseline.id }

    ["40.0", "01/05/2026", "01/09/2026"].each { |value| assert_select ".evm-facts dd", value }
  end
end

# The page that shows a report: the table of the values, then the text of the report.
class EvmreportsShowPageTest < Redmine::ControllerTest
  tests EvmreportsController
  include EvmFunctionalTestSupport
  include EvmReportTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
    @baseline = create_baseline("baseline", Time.utc(2026, 1, 1), [])
    @first = create_report(Date.new(2026, 1, 5), "first", evm_pv: 10.0, evm_ev: 8.0)
    @second = create_report(Date.new(2026, 1, 8), "h3. This week\n\n# Late <script>alert(1)</script>",
                            evm_pv: 32.0, evm_ev: 20.0)
  end

  def test_the_table_of_the_values_comes_before_the_text
    with_settings text_formatting: "textile" do
      get :show, params: { project_id: @project.id, id: @second.id }
    end

    assert_response :success
    assert_select ".evm-document > div.autoscroll ~ div.wiki h3", /This week/
    assert_select ".evm-document .wiki ol li", /Late/
    assert_select ".evm-document .wiki script", 0
    assert_select "#content input, #content textarea", 0
  end

  def test_the_values_of_the_report_the_previous_one_and_the_difference
    get :show, params: { project_id: @project.id, id: @second.id }

    assert_select "tr.evm-document-current td.evm-pv", "32.0"
    assert_select "tr.evm-document-previous td.evm-pv", "10.0"
    assert_select "tr.evm-document-difference td.evm-pv", "22.0"
    assert_select "tr.evm-document-difference td.evm-ev", "12.0"
  end

  def test_the_first_report_has_no_previous_values
    get :show, params: { project_id: @project.id, id: @first.id }

    assert_select "tr.evm-document-previous td.evm-pv", "-"
    assert_select "tr.evm-document-difference td.evm-pv", "-"
  end
end
