require File.expand_path("evm_functional_test_helper", __dir__)

# The server only knows its own clock (or the time zone of the account), so the date of the
# device is used as the basis date of a page opened without one: the form of the options
# carries the data for the script evm_option_field.js, which opens the page again with it
# (see common/_option_field).
class EvmsControllerBasisDateTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_the_page_opens_again_with_the_date_of_the_device_when_no_basis_date_is_given
    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_select "form#query_form[data-evm-use-device-date][data-evm-server-date=?]",
                  User.current.time_to_date(Time.current).to_s
  end

  def test_the_page_opens_again_when_the_basis_date_is_blank
    get :index, params: { project_id: @project.id, basis_date: "" }

    assert_select "form#query_form[data-evm-use-device-date]"
  end

  def test_the_page_does_not_open_again_when_a_basis_date_is_given
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_response :success
    assert_select "form#query_form[data-evm-use-device-date]", 0
    assert_select "form#query_form[data-evm-server-date=?]", "2026-01-08"
    assert_select "input#basis_date[value=?]", "2026-01-08"
  end

  def test_a_basis_date_out_of_the_range_is_today
    get :index, params: { project_id: @project.id, basis_date: "3000-01-01" }

    assert_response :success
    assert_select "input#basis_date[value=?][min=?][max=?]",
                  User.current.time_to_date(Time.current).to_s, "2000-01-01", "2099-12-31"
  end

  def test_the_clear_link_uses_the_date_of_the_device
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select "a.icon-reload[data-evm-clear]"
    assert_select "a.icon-reload[href*=?]", "basis_date=#{User.current.time_to_date(Time.current)}"
  end

  # The script and the handlers are not in the page: they are in assets/javascripts/evm_option_field.js.
  def test_the_page_has_no_inline_script_for_the_option_field
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select "script[src*=evm_option_field]"
    assert_not_includes response.body, "evmBrowserToday"
    assert_select "a[data-evm-apply]"
    assert_select "#query_form_content a[onclick*=submit]", 0
  end
end
