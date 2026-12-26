require File.expand_path("evm_functional_test_helper", __dir__)

# The main page when a divisor of an EVM value is 0: it is shown (no error).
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
