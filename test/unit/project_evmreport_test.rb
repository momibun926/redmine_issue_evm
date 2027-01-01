require File.expand_path("../test_helper", __dir__)

# ProjectEvmreport: the title on the activity page and the unit of the values.
class ProjectEvmreportTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :enabled_modules

  def test_the_title_on_the_activity_page_tells_new_from_edited
    report = ProjectEvmreport.create!(project_id: 1, author_id: 2, status_date: Date.new(2026, 1, 8),
                                      report_text: "Report")

    assert_equal I18n.t(:label_activity_message_report_new), report.event_title

    report.update_columns(updated_on: report.created_on + 1.minute) # rubocop:disable Rails/SkipsModelValidations

    assert_equal I18n.t(:label_activity_message_report_edit), report.event_title
  end

  # db/migrate/013_add_evm_unit_to_project_evmreports.rb: the reports that were there are in days
  def test_a_report_is_in_days_unless_it_says_otherwise
    column = ProjectEvmreport.columns_hash["evm_unit"]

    assert_equal ["day", false], [column.default, column.null]
  end

  def test_the_values_can_be_read_in_the_other_unit
    report = ProjectEvmreport.new(evm_unit: "day", evm_bac: 2.5)
    assert_equal [2.5, 20.0], [report.evm_value_in(:evm_bac, "day", 8), report.evm_value_in(:evm_bac, "hour", 8)]
    assert_nil report.evm_value_in(:evm_pv, "hour", 8)

    report = ProjectEvmreport.new(evm_unit: "hour", evm_bac: 20.0)
    assert_equal [2.5, 20.0], [report.evm_value_in(:evm_bac, "day", 8), report.evm_value_in(:evm_bac, "hour", 8)]
  end

  def test_the_activity_page_links_to_the_report
    report = ProjectEvmreport.create!(project_id: 1, author_id: 2, status_date: Date.new(2026, 1, 8),
                                      report_text: "Report")

    assert_equal({ controller: "evmreports", action: :show, project_id: Project.find(1), id: report.id },
                 report.event_url.except(:only_path))
  end

  def test_the_reports_a_user_may_see_are_those_of_the_projects_with_the_permission
    EnabledModule.create!(project_id: 1, name: "Issuevm")
    report = ProjectEvmreport.create!(project_id: 1, author_id: 2, status_date: Date.new(2026, 1, 8),
                                      report_text: "Report")

    assert_includes ProjectEvmreport.visible(User.find(1)), report
    assert_not_includes ProjectEvmreport.visible(User.anonymous), report
  end

  # As the basis date of the pages
  def test_a_status_date_out_of_the_range_is_not_saved
    %w[1999-12-31 2100-01-01 9999-12-31].each do |date|
      report = ProjectEvmreport.new(project_id: 1, author_id: 2, status_date: date, report_text: "Report")

      assert_not report.valid?, date
      assert report.errors.include?(:status_date), date
    end
  end

  def test_a_report_saved_out_of_the_range_can_still_be_edited
    report = ProjectEvmreport.create!(project_id: 1, author_id: 2, status_date: Date.new(2026, 1, 8),
                                      report_text: "Report")
    report.update_columns(status_date: Date.new(9999, 12, 31)) # rubocop:disable Rails/SkipsModelValidations

    assert report.reload.update(report_text: "Edited")
  end
end
