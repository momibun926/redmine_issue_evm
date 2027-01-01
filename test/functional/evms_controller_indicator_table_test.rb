require File.expand_path("evm_functional_test_helper", __dir__)

# The table of the EVM values on the main page (the "EVM" tab): one table of
# two rows, in hours and in days, so that it can be copied into a spreadsheet
# as it is. SV, CV, SPI, CPI and CR are in the colors of the badges of the cards.
#
# The scenario project (see EvmFunctionalTestSupport) on 2026-01-08:
# BAC 60h, PV 32h, EV 20h, AC 16h, SPI 0.63, CPI 1.25, CR 0.79.
class EvmsControllerIndicatorTableTest < Redmine::ControllerTest
  # The tab of the EVM values
  EVM_TAB = ".tab-wrap > div.tab-content:nth-of-type(3)".freeze

  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_one_table_with_a_row_in_hours_and_a_row_in_days
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_response :success
    assert_select "#{EVM_TAB} table.evm-indicator-table", 1
    rows = css_select("#{EVM_TAB} table.evm-indicator-table tr")
    assert_equal 4, rows.size # two rows of headers, hours, days
    assert_equal %w[BAC PV EV AC], rows[1].css("th").map(&:text).values_at(0, 2, 3, 4)
    assert_equal "60.0", rows[2].at("td#BAC_HOURS").text
    assert_equal "7.5", rows[3].css("td")[0].text
  end

  # The look of the table is in the stylesheet (it had an id and the attributes border and bordercolor).
  def test_the_table_has_a_class_and_no_id_or_border_attributes
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select "#{EVM_TAB} table.evm-indicator-table:not([id]):not([border]):not([bordercolor])", 1
  end

  # 2026-01-09: PV 40h, EV 20h, AC 16h. TCPI = (60 - 20) / (60 - 16); ES 2.5 days of AT 5
  def test_the_ratios_have_two_decimals
    get :index, params: { project_id: @project.id, basis_date: "2026-01-09" }

    rows = css_select("#{EVM_TAB} table.evm-indicator-table tr")
    assert_equal %w[0.50 1.25 0.63], rows[2].css("td[class^=evm-cell]").map(&:text).last(3)
    assert_equal %w[0.50 1.25 0.63], rows[3].css("td[class^=evm-cell]").map(&:text).last(3)
    assert_equal %w[0.91 0.91], [rows[2].css("td").last.text, rows[3].css("td").last.text]
    assert_select "table.evm-indicator-table td", text: "0.50", count: 3
  end

  # The same judgement as the cards: SV caution, CV good, SPI late, CPI good, CR late.
  def test_the_indicators_are_in_the_colors_of_the_cards
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    rows = css_select("#{EVM_TAB} table.evm-indicator-table tr")
    expected = %w[evm-cell-caution evm-cell-good evm-cell-late evm-cell-good evm-cell-late]
    assert_equal expected, rows[2].css("td[class^=evm-cell]").pluck("class")
    assert_equal expected, rows[3].css("td[class^=evm-cell]").pluck("class")
    assert_select "#{EVM_TAB} td#SV_HOURS.evm-cell-caution"
  end
end
