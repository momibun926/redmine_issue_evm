require File.expand_path("evm_functional_test_helper", __dir__)

# The main page when a divisor of an EVM value is 0: it is shown (no error),
# and the values that cannot be calculated are "-".
class EvmsControllerZeroDivisionTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport

  tests EvmsController

  setup do
    sign_in_as_project_member
    create_evm_setting
    Issue.where(project_id: @project.id).find_each(&:destroy)
    TimeEntry.where(project_id: @project.id).delete_all
  end

  def test_the_page_is_shown_when_spi_rounds_to_zero
    create_issue("Large", [Date.new(2026, 1, 5), Date.new(2026, 1, 9)], 500)
    create_closed_issue("Small", [Date.new(2026, 1, 5), Date.new(2026, 1, 9)], 0.5)

    show "2026-01-07"

    assert controller_ivar("evm_chart_data")[:ev_forecast].compact.empty?
  end

  def test_the_page_is_shown_when_neither_ev_nor_ac_has_hours
    create_closed_issue("No estimate", [Date.new(2026, 1, 5), Date.new(2026, 1, 9)], nil)
    issue = create_issue("Open", [Date.new(2026, 1, 5), Date.new(2026, 1, 9)], 8)
    create_time_entry(issue, Date.new(2026, 1, 5), 0)

    show "2026-01-08"
  end

  def test_cpi_cr_and_the_forecasts_are_dashes_without_spent_time
    create_closed_issue("Done", [Date.new(2026, 1, 5), Date.new(2026, 1, 9)], 8)
    create_issue("Open", [Date.new(2026, 1, 5), Date.new(2026, 1, 9)], 8)

    show "2026-01-07"

    # CPI, CR, EAC, ETC and VAC, of the hours and of the days
    rows = css_select("table.evm-indicator-table").first.css("tr").drop(2)
    cells = rows.flat_map { |row| row.css("td").to_a.last(7)[1..5] }
    texts = cells.map { |cell| cell.text.strip }
    assert_equal ["-"] * 10, texts
    assert_empty cells.pluck("class").compact.grep(/evm-cell/)
    # the cards of CPI and CR show "-" without a judgement
    %w[CPI CR].each do |name|
      card = css_select(".evm-cards-status .evm-card").find { |c| c.at(".evm-card-name").text == name }
      assert_equal "-", card.at(".evm-card-value").text.strip
      assert_nil card.at(".evm-badge")
    end
  end

  def test_tcpi_is_a_dash_when_ac_has_reached_bac
    done = create_closed_issue("Done", [Date.new(2026, 1, 5), Date.new(2026, 1, 9)], 8)
    create_issue("Open", [Date.new(2026, 1, 5), Date.new(2026, 1, 9)], 8)
    create_time_entry(done, Date.new(2026, 1, 6), 16)

    show "2026-01-07"

    # the last cell of each of the two rows of the EVM table
    assert_select "table.evm-indicator-table" do |tables|
      cells = tables.first.css("tr").drop(2).map { |row| row.css("td").last.text.strip }
      assert_equal ["-", "-"], cells
    end
  end

  def test_teac_and_tvac_are_dashes_when_nothing_is_earned
    create_issue("Open", [Date.new(2026, 1, 5), Date.new(2026, 1, 9)], 8)

    show "2026-01-07"

    # date, SAC, ES, AT, TV, TPI, TEAC, TVAC
    cells = css_select("table.evm-indicator-table").last.css("td").map { |cell| cell.text.strip }
    assert_equal ["-", "-"], cells.last(2)
  end

  def test_tpi_is_a_dash_when_finished_before_the_planned_start_date
    create_closed_issue("Early", [Date.new(2026, 2, 2), Date.new(2026, 2, 6)], 8)

    show "2026-02-03"

    assert_no_match(/Infinity|NaN/, css_select("table.evm-indicator-table").text)
    # date, SAC, ES, AT, TV, TPI
    assert_equal "-", css_select("table.evm-indicator-table").last.css("td")[5].text.strip
  end

  def test_tpi_is_a_dash_on_a_status_date_before_the_planned_start_date
    create_issue("Later", [Date.new(2026, 2, 2), Date.new(2026, 2, 6)], 8)

    show "2026-01-30"

    assert_equal "-", css_select("table.evm-indicator-table").last.css("td")[5].text.strip
  end

  private

  def show(basis_date)
    get :index, params: { project_id: @project.id, basis_date: basis_date }
    assert_response :success
  end

  def create_issue(subject, dates, hours)
    create_scenario_issue(@project, subject, dates, hours)
  end

  # closed on 2026-01-06
  def create_closed_issue(subject, dates, hours)
    issue = create_scenario_issue(@project, subject, dates, hours, status_id: 5, done_ratio: 100)
    update_issue_columns(issue, closed_on: Time.utc(2026, 1, 6, 3))
    issue
  end
end
