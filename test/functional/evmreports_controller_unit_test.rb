require File.expand_path("evm_functional_test_helper", __dir__)

# The unit of the EVM values of the reports: the one of the setting when a report is written, saved
# with the report. The reports of the setup are in days, as those of 7.0.6 or earlier.
class EvmreportsControllerUnitTest < Redmine::ControllerTest
  tests EvmreportsController
  include EvmFunctionalTestSupport
  include EvmReportTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
    @baseline = create_baseline("baseline", Time.utc(2026, 1, 1),
                                [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])
    @previous = create_report(Date.new(2026, 1, 5), "report of the 5th")
    @same_day = create_report(Date.new(2026, 1, 8), "report of the 8th")
  end

  def test_new_has_the_evm_values_in_days_when_the_setting_shows_days
    Evmsetting.find_by(project_id: @project.id).update!(display_unit: "day")
    get :new, params: new_report_params

    assert_equal [7.5, 4.0, 2.5, 2.0, -1.5, 0.5], evm_values(controller_ivar(:evm_report))
    assert_unit_of_the_report :label_display_unit_day
  end

  def test_the_list_shows_the_unit_of_each_report
    @same_day.update!(evm_unit: "hour")
    get :index, params: { project_id: @project.id }

    units = %i[label_display_unit_hour label_display_unit_day].map { |key| I18n.t(key) }
    assert_equal units, css_select("td.evm_unit").map(&:text)
  end

  # 1.0 day of the previous report is 8 hours
  def test_the_difference_from_a_report_in_days_is_in_the_unit_of_the_report
    get :new, params: new_report_params

    assert_row_unit :label_report_evm_previous, :label_display_unit_day
    assert_row_unit :label_report_evm_difference, :label_display_unit_hour
    assert_select "input#evm_previous_bac[value=?]", "1.0"
    assert_select "input#evm_difference_bac[value=?]", "52.0"
  end

  def test_a_saved_report_keeps_its_unit_when_the_setting_changes
    @same_day.update!(evm_unit: "hour", evm_bac: 20.0)
    Evmsetting.find_by(project_id: @project.id).update!(display_unit: "day")

    get :show, params: { project_id: @project.id, id: @same_day.id }

    assert_select ".evm-document > h4", "EVM (#{I18n.t(:label_display_unit_hour)})"
    assert_select "tr.evm-document-difference td.evm-bac", "12.0"

    get :edit, params: { project_id: @project.id, id: @same_day.id }

    assert_unit_of_the_report :label_display_unit_hour
    assert_select "input[type=hidden]#project_evmreport_evm_unit[value=?]", "hour"
    assert_select "input#evm_difference_bac[value=?]", "12.0"
  end

  def test_without_an_earlier_report_the_previous_row_has_no_unit
    get :new, params: new_report_params.merge(status_date: "2026-01-01")

    assert_includes row_names, I18n.t(:label_report_evm_previous)
  end

  def test_new_has_the_evm_values_in_hours_when_the_setting_shows_hours
    get :new, params: new_report_params

    assert_response :success
    assert_unit_of_the_report :label_display_unit_hour
    report = controller_ivar(:evm_report)
    assert_equal @project.id, report.project_id
    assert_equal @baseline.id, report.baseline_id
    assert_equal Date.new(2026, 1, 8), report.status_date
    assert_equal [60.0, 32.0, 20.0, 16.0, -12.0, 4.0], evm_values(report)
  end

  # The setting can change between the form and the save: the values are in the unit of the form
  def test_create_saves_the_unit_of_the_form
    post :create, params: { project_id: @project.id,
                            project_evmreport: report_params(Date.new(2026, 1, 9)).merge(evm_unit: "day") }

    assert_equal "day", ProjectEvmreport.find_by!(status_date: Date.new(2026, 1, 9)).evm_unit
  end

  private

  def evm_values(report)
    report.attributes.values_at(*ProjectEvmreport::EVM_VALUES.map(&:to_s))
  end

  def assert_unit_of_the_report(unit)
    assert_row_unit :label_report_evm_report, unit
  end

  def assert_row_unit(name, unit)
    assert_includes row_names, "#{I18n.t(name)} (#{I18n.t(unit)})"
  end

  # The names of the rows of the table of the values
  def row_names
    css_select("table.evm-report-values td:first-child").map { |cell| cell.text.squish }
  end
end
