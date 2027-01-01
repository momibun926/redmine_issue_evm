require File.expand_path("evm_functional_test_helper", __dir__)

# Functional tests of EvmsettingsController (the project's EVM plugin setting).
class EvmsettingsControllerTest < Redmine::ControllerTest
  # No user has this id.
  DELETED_USER_ID = 999_999

  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
  end

  def test_new
    get :new, params: { project_id: @project.id }

    assert_response :success
    assert controller_ivar(:evm_settings).new_record?
    assert_select "form"
  end

  def test_edit_has_the_back_link_with_an_icon
    create_evm_setting

    get :edit, params: { project_id: @project.id, id: 1 }

    assert_link_icon back_label(:label_nav_main), "arrow-narrow-left"
  end

  def test_create_saves_the_setting_for_the_project_and_the_current_user
    assert_difference "Evmsetting.count", 1 do
      post :create, params: { project_id: @project.id, evmsetting: setting_params }
    end

    assert_redirected_to "/projects/#{@project.id}/evms"
    setting = Evmsetting.find_by!(project_id: @project.id)
    assert_equal 2, setting.user_id
    assert setting.view_forecast
    assert_equal ["method3", 7.5, 0.8, 0.7, 0.6, "us"],
                 [setting.etc_method, setting.basis_hours, setting.threshold_spi, setting.threshold_cpi,
                  setting.threshold_cr, setting.region]
  end

  def test_create_with_invalid_values_shows_the_form_again
    assert_no_difference "Evmsetting.count" do
      post :create, params: { project_id: @project.id, evmsetting: setting_params.merge(basis_hours: 0) }
    end

    assert_response :success
    assert_select "form"
  end

  def test_edit_shows_the_setting_and_the_user_who_saved_it
    create_evm_setting

    get :edit, params: { project_id: @project.id, id: 1 }

    assert_response :success
    assert_equal @project.id, controller_ivar(:evm_settings).project_id
    assert_equal User.find(2).name, controller_ivar(:update_user)
  end

  def test_update_changes_the_setting_and_records_the_user
    setting = create_evm_setting(user_id: 3)

    patch :update, params: { project_id: @project.id, id: setting.id,
                             evmsetting: { basis_hours: 6, etc_method: "method1", region: "us" } }

    assert_redirected_to "/projects/#{@project.id}/evms"
    setting.reload
    assert_equal [6.0, "method1", "us", 2], [setting.basis_hours, setting.etc_method, setting.region, setting.user_id]
  end

  # Redmine does not reassign the plugin's user_id when a user is deleted,
  # so the setting can point at a user that no longer exists. (A locked user
  # still exists and was never a problem.)
  def test_edit_opens_when_the_user_who_saved_it_was_deleted
    create_evm_setting(user_id: DELETED_USER_ID)

    get :edit, params: { project_id: @project.id, id: 1 }

    assert_response :success
    assert_nil controller_ivar(:update_user)
    assert_select "form"
  end

  def test_update_works_when_the_user_who_saved_it_was_deleted
    setting = create_evm_setting(user_id: DELETED_USER_ID)

    patch :update, params: { project_id: @project.id, id: setting.id, evmsetting: { basis_hours: 6 } }

    assert_redirected_to "/projects/#{@project.id}/evms"
    assert_equal [6.0, 2], [setting.reload.basis_hours, setting.user_id]
  end

  def test_update_with_invalid_values_shows_the_form_again
    setting = create_evm_setting

    patch :update, params: { project_id: @project.id, id: setting.id, evmsetting: { threshold_spi: 1.5 } }

    assert_response :success
    assert_equal 0.9, setting.reload.threshold_spi
  end

  def test_new_has_the_judgement_fields_with_the_defaults_selected
    get :new, params: { project_id: @project.id }

    assert_response :success
    %w[sv cv spi cpi cr].each do |name|
      assert_select "input#evmsetting_caution_#{name}[type=text]", 1
      assert_select "input#evmsetting_threshold_#{name}[type=text]", 1
    end
    assert_select "select#evmsetting_color_scheme option[selected][value=standard]", 1
    assert_select "input#evmsetting_display_unit_hour[checked]", 1
    assert_select "input#evmsetting_display_unit_day[checked]", 0
  end

  def test_create_saves_the_judgement_values
    post :create, params: { project_id: @project.id,
                            evmsetting: setting_params.merge(judgement_params) }

    setting = Evmsetting.find_by!(project_id: @project.id)
    assert_equal [-8.0, -4.0], [setting.threshold_sv, setting.threshold_cv]
    assert_equal [-2.0, -1.0], [setting.caution_sv, setting.caution_cv]
    assert_equal [0.95, 0.97, 0.99], [setting.caution_spi, setting.caution_cpi, setting.caution_cr]
    assert_equal %w[colorblind day], [setting.color_scheme, setting.display_unit]
  end

  def test_create_with_blank_judgement_values_keeps_them_null
    post :create, params: { project_id: @project.id,
                            evmsetting: setting_params.merge(threshold_sv: "", caution_spi: "") }

    setting = Evmsetting.find_by!(project_id: @project.id)
    assert_nil setting.threshold_sv
    assert_nil setting.caution_spi
  end

  def test_edit_shows_the_saved_judgement_values
    create_evm_setting(threshold_sv: -12, caution_cr: 0.97, color_scheme: "mono", display_unit: "day")

    get :edit, params: { project_id: @project.id, id: 1 }

    assert_select "input#evmsetting_threshold_sv[value=?]", "-12.0"
    assert_select "input#evmsetting_caution_cr[value=?]", "0.97"
    assert_select "select#evmsetting_color_scheme option[selected][value=mono]", 1
    assert_select "input#evmsetting_display_unit_day[checked]", 1
  end

  def test_update_with_a_caution_value_below_the_late_value_shows_the_form_again
    setting = create_evm_setting

    patch :update, params: { project_id: @project.id, id: setting.id, evmsetting: { caution_spi: 0.5 } }

    assert_response :success
    assert_select "#errorExplanation"
    assert_nil setting.reload.caution_spi
  end

  def test_update_with_an_unknown_color_scheme_shows_the_form_again
    setting = create_evm_setting

    patch :update, params: { project_id: @project.id, id: setting.id, evmsetting: { color_scheme: "neon" } }

    assert_response :success
    assert_nil setting.reload.color_scheme
  end

  def test_without_the_manage_permission_everything_is_denied
    Role.find(1).remove_permission!(:manage_evmsettings)

    get :new, params: { project_id: @project.id }
    assert_response :forbidden
    assert_no_difference "Evmsetting.count" do
      post :create, params: { project_id: @project.id, evmsetting: setting_params }
    end
    assert_response :forbidden
  end

  # the columns are gone (migration 015), and a request that still sends them is not an error
  def test_update_ignores_the_old_display_options
    setting = create_evm_setting(user_id: 3)

    patch :update, params: { project_id: @project.id, id: setting.id,
                             evmsetting: { basis_hours: 6, view_performance: "1", view_issuelist: "1" } }

    assert_equal 6, setting.reload.basis_hours
  end

  # ---- back to the page the setting was opened from (back_url) -----------------

  def test_the_form_keeps_the_page_it_was_opened_from
    create_evm_setting
    from = "/projects/#{@project.to_param}/evms?basis_date=2026-01-20"

    get :edit, params: { project_id: @project.id, id: 1, back_url: from }

    assert_select "form input[type=hidden][name=back_url][value=?]", from
    assert_select "a.icon-arrow-narrow-left[href=?]", from
  end

  def test_update_goes_back_to_the_page_it_was_opened_from
    setting = create_evm_setting(user_id: 3)
    from = "/projects/#{@project.to_param}/evms?basis_date=2026-01-20"

    patch :update, params: { project_id: @project.id, id: setting.id, evmsetting: { basis_hours: 6 }, back_url: from }

    assert_redirected_to from
  end

  def test_update_ignores_an_address_of_another_site
    setting = create_evm_setting(user_id: 3)

    patch :update, params: { project_id: @project.id, id: setting.id, evmsetting: { basis_hours: 6 },
                             back_url: "https://example.com/" }

    assert_redirected_to "/projects/#{@project.id}/evms"
  end

  private

  def judgement_params
    { threshold_sv: -8, threshold_cv: -4, caution_sv: -2, caution_cv: -1,
      caution_spi: 0.95, caution_cpi: 0.97, caution_cr: 0.99,
      color_scheme: "colorblind", display_unit: "day" }
  end

  def setting_params
    { view_forecast: "1", basis_hours: 7.5,
      etc_method: "method3", exclude_holidays: "1", region: "us",
      threshold_spi: 0.8, threshold_cpi: 0.7, threshold_cr: 0.6 }
  end
end
