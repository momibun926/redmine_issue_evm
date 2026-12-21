require File.expand_path("../test_helper", __dir__)

# ProjectEvmreport: the title on the activity page.
class ProjectEvmreportTest < ActiveSupport::TestCase
  fixtures :projects, :users

  def test_the_title_on_the_activity_page_tells_new_from_edited
    report = ProjectEvmreport.create!(project_id: 1, author_id: 2, status_date: Date.new(2026, 1, 8),
                                      report_text: "Report")

    assert_equal I18n.t(:label_activity_message_report_new), report.event_title

    report.update_columns(updated_on: report.created_on + 1.minute) # rubocop:disable Rails/SkipsModelValidations

    assert_equal I18n.t(:label_activity_message_report_edit), report.event_title
  end
end
