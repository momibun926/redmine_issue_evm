require File.expand_path("evm_functional_test_helper", __dir__)

# The status date that the page of a new baseline proposes: today of the user.
class EvmbaselinesControllerNewStatusDateTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport

  tests EvmbaselinesController

  def setup
    sign_in_as_project_member
  end

  # 20:00 UTC on January 7 is already January 8 in Japan
  def test_new_proposes_today_of_a_user_east_of_utc
    assert_proposed_status_date Date.new(2026, 1, 8), "Tokyo", Time.utc(2026, 1, 7, 20)
  end

  # 03:00 UTC on January 8 is still January 7 in New York
  def test_new_proposes_today_of_a_user_west_of_utc
    assert_proposed_status_date Date.new(2026, 1, 7), "Eastern Time (US & Canada)", Time.utc(2026, 1, 8, 3)
  end

  private

  def assert_proposed_status_date(expected, time_zone, now)
    User.find(2).pref.update!(time_zone: time_zone)
    travel_to now do
      get :new, params: { project_id: @project.id }
    end

    assert_response :success
    assert_select "input[name=?][value=?]", "evmbaseline[based_on]", expected.to_s
  end
end
