require File.expand_path("evm_functional_test_helper", __dir__)

# Markup of the main EVM page that the browser has to interpret correctly:
# the labels of the options and the wrapper that scopes the plugin's CSS.
# (The rows of the incomplete issue list are tested with its own page,
# EvmincompletesControllerTest.)
class EvmsControllerMarkupTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_the_label_of_the_option_checkboxes_points_at_the_checkbox
    get :index, params: { project_id: @project.id, basis_date: "2026-01-12" }

    %w[display_explanation].each do |id|
      assert_select "input[type=checkbox]##{id}", 1
      assert_select "label[for=#{id}]", 1
    end
  end

  # The options in the layout of the options of Redmine's issue list: a label at the left, the field
  # at the right, one row each.
  def test_the_options_are_in_the_layout_of_redmine
    create_baseline("plan", Time.utc(2026, 1, 3), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-12" }

    assert_select "fieldset#options #list-definition > div", 3
    assert_select "#list-definition > div > div.field > label[for=basis_date]"
    assert_select "#list-definition > div > div.field > label[for=evmbaseline_id]"
    assert_select "#list-definition label.inline > input#display_explanation"
    assert_select ".evm-div-col", 0
  end

  def test_the_page_is_wrapped_to_scope_the_plugin_css
    get :index, params: { project_id: @project.id, basis_date: "2026-01-12" }

    assert_select "#content > div.evm-page"
  end

  def test_the_page_has_the_color_scheme_of_the_setting
    Evmsetting.where(project_id: @project.id).update_all(color_scheme: "mono") # rubocop:disable Rails/SkipsModelValidations

    get :index, params: { project_id: @project.id, basis_date: "2026-01-12" }

    assert_select "#content > div.evm-page.evm-scheme-mono"
  end

  def test_without_a_color_scheme_it_is_the_standard_one
    get :index, params: { project_id: @project.id, basis_date: "2026-01-12" }

    assert_select "#content > div.evm-page.evm-scheme-standard"
  end

  def test_the_explanation_in_the_sidebar_is_scoped_too
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", display_explanation: "true" }

    assert_select "#sidebar section.evm-page h4"
  end
end
