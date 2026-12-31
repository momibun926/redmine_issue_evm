require File.expand_path("evm_functional_test_helper", __dir__)

# Every input of the setting form has a label that points at it, so that a
# click on the text of the label operates the input.
class EvmsettingsControllerLabelsTest < Redmine::ControllerTest
  tests EvmsettingsController
  include EvmFunctionalTestSupport

  INPUTS = "input[type=text], input[type=checkbox], input[type=radio], select".freeze

  def setup
    sign_in_as_project_member
  end

  def test_new_has_a_label_for_every_input
    get :new, params: { project_id: @project.id }

    assert_response :success
    assert_every_input_has_a_label
  end

  def test_edit_has_a_label_for_every_input
    create_evm_setting

    get :edit, params: { project_id: @project.id, id: 1 }

    assert_response :success
    assert_every_input_has_a_label
  end

  def test_the_labels_of_the_etc_methods_point_at_their_radio_buttons
    get :new, params: { project_id: @project.id }

    %w[method1 method2 method3].each do |method|
      assert_select "input[type=radio]#evmsetting_etc_method_#{method}", 1
      assert_select "label[for=evmsetting_etc_method_#{method}]", 1
    end
  end

  def test_the_page_is_wrapped_to_scope_the_plugin_css
    get :new, params: { project_id: @project.id }

    assert_select "#content > div.evm-page form"
  end

  def test_the_first_box_is_named_after_the_working_days_and_the_hours_in_it
    get :new, params: { project_id: @project.id }

    assert_select "fieldset.box:first-of-type" do
      assert_select "legend", text: I18n.t(:label_working_days_and_hours)
      assert_select "#evmsetting_basis_hours, #evmsetting_exclude_holidays, #evmsetting_region", 3
    end
  end

  # A positive threshold of SV is refused, and the error names the field as
  # the form does (not "Threshold sv").
  def test_an_error_names_the_field_by_its_label
    setting = create_evm_setting

    patch :update, params: { project_id: @project.id, id: setting.id, evmsetting: { threshold_sv: 16 } }

    assert_response :success
    assert_select "#errorExplanation li", text: /\A#{Regexp.escape(I18n.t(:field_threshold_sv))} /
    assert_nil setting.reload.threshold_sv
  end

  private

  def assert_every_input_has_a_label
    inputs = css_select("form #{INPUTS.split(', ').join(', form ')}")
    assert_operator inputs.size, :>=, 12
    inputs.each do |input|
      assert input["id"].present?, "an input without id: #{input}"
      assert_select "label[for=#{input['id']}]", 1, "no label for #{input['id']}"
    end
  end
end
