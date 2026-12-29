require File.expand_path("evm_functional_test_helper", __dir__)

# The tables of the EVM values of the breakdown pages and of the earned
# schedule on the main page: one table each, to copy into a spreadsheet as it
# is (the breakdown pages: one row, in the display unit of the setting).
#
# The scenario project (see EvmFunctionalTestSupport) on 2026-01-08: issue 1
# (version "Release 1") 40h, PV 32h, EV 20h, AC 16h: SPI 0.63, CPI 1.25.
class EvmVersionsTablesTest < Redmine::ControllerTest
  tests EvmversionsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
    @version = Version.find_by!(project_id: @project.id, name: "Release 1")
  end

  def test_the_table_of_an_item_has_one_row_in_hours_by_default
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_version_id: [@version.id] }

    assert_response :success
    rows = css_select("table.evm-indicator-table tr")
    assert_equal 2, rows.size
    assert_equal [I18n.t(:field_fixed_version), "BAC", "PV", "EV", "AC"],
                 rows[0].css("th").map(&:text).values_at(0, 1, 3, 4, 5)
    assert_equal %w[40.0 32.0 20.0 16.0], rows[1].css("td").map(&:text).values_at(1, 3, 4, 5)
    assert_match(/Release 1\z/, rows[1].at_css("td.evm-item-name").text)
    rows[1].css("td").to_a.last(3).each { |cell| assert_match(/\A\d+\.\d\d\z/, cell.text) }
    assert_select "p.evm-value-unit", text: I18n.t(:text_values_in_unit, unit: I18n.t(:label_display_unit_hour))
  end

  def test_the_table_is_in_days_when_the_display_unit_is_day
    Evmsetting.where(project_id: @project.id).update_all(display_unit: "day") # rubocop:disable Rails/SkipsModelValidations

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_version_id: [@version.id] }

    rows = css_select("table.evm-indicator-table tr")
    assert_equal 2, rows.size
    assert_equal %w[5.0 4.0 2.5 2.0], rows[1].css("td").map(&:text).values_at(1, 3, 4, 5)
    assert_select "p.evm-value-unit", text: I18n.t(:text_values_in_unit, unit: I18n.t(:label_display_unit_day))
  end

  # With the chart, the item has a heading of its own
  def test_the_table_has_no_names_when_the_charts_are_shown
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_version_id: [@version.id],
                          display_chart: true }

    rows = css_select("table.evm-indicator-table tr")
    assert_equal 2, rows.size
    assert_equal "BAC", rows[0].at_css("th").text
    assert_equal "40.0", rows[1].at_css("td").text
    assert_select "td.evm-item-name", 0
    assert_match(/Release 1\z/, css_select("section > h3").sole.text)
  end

  # SV, CV, SPI, CPI and CR in the colors of the badges of the main page.
  def test_the_indicators_are_in_the_colors_of_their_judgement
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_version_id: [@version.id] }

    headers = css_select("table.evm-indicator-table tr")[0].css("th").map(&:text)
    cells = css_select("table.evm-indicator-table tr")[1].css("td")
    judged = %w[SV CV SPI CPI CR].index_with { |name| cells[headers.index(name)]["class"].to_s }
    assert_equal "evm-cell-late", judged["SPI"] # 0.63
    assert_equal "evm-cell-good", judged["CPI"] # 1.25
    judged.each_value { |css_class| assert_match(/\Aevm-cell-(good|caution|late)\z/, css_class) }
  end

  # SV and CV are judged in hours (the thresholds of the setting are in hours), also in days.
  def test_sv_and_cv_are_judged_in_hours_when_the_table_is_in_days
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_version_id: [@version.id] }
    in_hours = value_cell_classes
    Evmsetting.where(project_id: @project.id).update_all(display_unit: "day") # rubocop:disable Rails/SkipsModelValidations

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_version_id: [@version.id] }

    assert_equal in_hours, value_cell_classes
  end

  def test_the_page_has_the_color_scheme_of_the_setting
    Evmsetting.where(project_id: @project.id).update_all(color_scheme: "mono") # rubocop:disable Rails/SkipsModelValidations

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_version_id: [@version.id] }

    assert_select "#content > div.evm-page.evm-scheme-mono"
  end

  private

  def value_cell_classes
    css_select("table.evm-indicator-table tr")[1].css("td").map { |cell| cell["class"].to_s }
  end
end

class EvmsEarnedScheduleTableTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  # One table of one row (in days), to copy into a spreadsheet as it is.
  def test_the_table_of_the_earned_schedule
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    es = ".tab-wrap > div.tab-content:nth-of-type(4)"
    assert_select "#{es} table.evm-indicator-table", 1
    headers = css_select("#{es} table.evm-indicator-table tr")[1].css("th").map(&:text)
    assert_equal %w[SAC ES AT TV TPI TEAC TVAC], headers
  end
end
