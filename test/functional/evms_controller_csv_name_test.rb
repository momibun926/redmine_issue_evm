require File.expand_path("evm_functional_test_helper", __dir__)

# The name of the CSV file of the main page has the status date of its values.
class EvmsControllerCsvNameTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport

  tests EvmsController

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  # 20:00 UTC on January 7 is already January 8 in Japan
  def test_without_a_status_date_the_file_is_named_after_today_of_the_user
    User.find(2).pref.update!(time_zone: "Tokyo")

    travel_to Time.utc(2026, 1, 7, 20) do
      get :index, params: { project_id: @project.id, format: "csv" }
    end

    assert_match(/filename="?evm_EVM scenario_2026-01-08\.csv"?/, response.headers["Content-Disposition"])
  end
end
