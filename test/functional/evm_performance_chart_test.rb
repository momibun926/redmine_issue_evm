require File.expand_path("evm_charts_test", __dir__)

# The performance chart of the main page gets the thresholds of late of SPI,
# CPI and CR, for the lines and the band the script draws.
class EvmPerformanceChartTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport
  include EvmChartAssertions

  def setup
    sign_in_as_project_member
  end

  def test_the_chart_has_the_thresholds_of_the_setting
    create_evm_setting(threshold_spi: 0.9, threshold_cpi: 0.8, threshold_cr: 0.85)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    data = chart_data("performance").sole
    assert_equal({ "spi" => 0.9, "cpi" => 0.8, "cr" => 0.85 }, data["thresholds"])
  end

  def test_the_label_of_the_line_has_the_placeholders_for_the_script
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    label = chart_data("performance").sole["thresholdLabel"]
    assert_equal I18n.t(:label_threshold_line, names: "{names}", value: "{value}"), label
    assert_includes label, "{names}"
    assert_includes label, "{value}"
  end

  def test_the_other_charts_have_no_thresholds
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_not chart_data("project").sole.key?("thresholds")
  end
end
