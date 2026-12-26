require File.expand_path("evm_functional_test_helper", __dir__)

# The lower part of the main EVM page: the trend and details, in four tabs.
class EvmsControllerTrendTabsTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_the_tabs_are_in_the_order_of_the_design
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    labels = css_select(".evm-section-trend .tab-wrap > label.tab-label").map { |label| label.text.strip }
    assert_equal %i[subtitle_evm_chart_main subtitle_evm_chart_performance subtitle_evm_indicator
                    subtitle_es_indicator].map { |key| I18n.t(key) }, labels
  end

  def test_the_evm_chart_is_the_first_tab_and_selected
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".tab-wrap > input.tab-switch[checked]", 1
    assert_select ".tab-wrap > input#TAB-01.tab-switch[checked]"
    assert_select ".tab-wrap > div.tab-content:nth-of-type(1) .evm-chart[data-evm-chart-kind-value=project]"
    assert_select ".tab-wrap > div.tab-content:nth-of-type(2) .evm-chart[data-evm-chart-kind-value=performance]"
  end

  def test_every_tab_is_a_radio_button_with_its_label
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    inputs = css_select(".tab-wrap > input.tab-switch[type=radio][name=tab][form=query_form]")
    assert_equal 4, inputs.size
    inputs.each { |input| assert_select "label.tab-label[for=?]", input["id"], 1 }
  end

  # The print has the cards and the EVM chart, whichever tab is selected (evm_main_print.css)
  def test_the_page_has_its_style_for_the_print
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", tab: "TAB-03" }

    links = css_select("head link[rel=stylesheet][media=print]")
    printed = links.map { |link| link["href"][%r{redmine_issue_evm/(\w+)}, 1] }
    assert_equal %w[issue_evm evm_main_print], printed
    assert_select ".tab-content-evm-chart", 1
    assert_select ".tab-content-evm-chart .evm-chart[data-evm-chart-kind-value=project][data-action*=beforeprint]"
  end

  def test_the_section_has_its_heading
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-section-trend .evm-section-head h3", text: I18n.t(:label_section_trend)
  end

  # The tabs belong to the form of the options: "Apply" sends the selected one.
  def test_the_tab_of_the_request_is_selected
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", tab: "TAB-03" }

    assert_select ".tab-wrap > input.tab-switch[checked]", 1
    assert_select ".tab-wrap > input#TAB-03[checked][value=TAB-03]"
  end

  def test_an_unknown_tab_is_the_first_one
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", tab: "TAB-99" }

    assert_select ".tab-wrap > input#TAB-01[checked]"
  end

  def test_the_form_of_the_options_is_there_for_the_tabs
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select "form#query_form"
  end
end
