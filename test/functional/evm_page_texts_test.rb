require File.expand_path("evm_functional_test_helper", __dir__)

# The texts of the pages in the language of the user (3d): the title of the
# page, the names of the series of the chart, and the explanation of the terms
# as a list of definitions.
class EvmsPageTextsTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_the_title_of_the_main_page_is_from_the_locale
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select "title", text: /\A#{Regexp.escape(I18n.t(:title_evm_tab))} - /
    assert_select "title", text: /Project tracking with EVM/, count: 0
  end

  # The main page has no sub title ("Main" is the name of the link back to it).
  def test_the_main_page_has_no_sub_title
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select "h3", text: I18n.t(:label_nav_main), count: 0
  end

  def test_the_names_of_the_series_of_the_chart_are_from_the_locale
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    template = css_select("div[data-evm-chart-kind-value='project'] template").sole
    labels = JSON.parse(template.inner_html)["seriesLabels"]
    assert_equal I18n.t(:label_chart_pv_baseline), labels["pv_baseline"]
    assert_equal I18n.t(:label_chart_ev_forecast), labels["ev_forecast"]
  end

  def test_the_explanation_is_a_box_of_definitions_for_each_group
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select "dialog .evm-explanation-groups > section.box", 4
    assert_select "dl.evm-explanation", 4
    assert_select "dl.evm-explanation-basis dt", text: "BAC"
    assert_select "dl.evm-explanation-forecast dd", text: I18n.t(:explanation_eac)
    assert_select "dl.evm-explanation-forecast dt", text: "TCPI"
    assert_select "[class*=evm-explanation] li", 0
  end

  # Every abbreviation in the header of the tables of the EVM and ES tabs has its explanation, and no other term
  def test_the_explanation_has_the_terms_of_the_tables
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    terms = css_select("dl.evm-explanation dt").map(&:text)
    headers = css_select(".evm-indicator-table tr:nth-child(2) th").map(&:text)
    assert_equal headers.sort, terms.sort
  end
end

class EvmversionsPageTitleTest < Redmine::ControllerTest
  tests EvmversionsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_the_title_has_the_page_and_the_title_of_the_plugin
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    expected = "#{I18n.t(:label_nav_version)} - #{I18n.t(:title_evm_tab)} - "
    assert_select "title", text: /\A#{Regexp.escape(expected)}/
  end
end
