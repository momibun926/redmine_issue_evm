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

  # The explanation of the terms is a dialog that the button at the top right opens, not an
  # option of the page any more: the main page has no checkbox of its own left.
  def test_the_explanation_is_opened_by_the_button_at_the_top_right
    get :index, params: { project_id: @project.id, basis_date: "2026-01-12" }

    assert_select ".evm-page-actions a[data-evm-dialog-open=evm-explanation]", 1
    assert_select "dialog.evm-explanation-dialog#evm-explanation", 1
    assert_select "dialog.evm-explanation-dialog [data-evm-dialog-close]", 1
    assert_select "fieldset#options input[type=checkbox]", 0
  end

  # The options in the layout of the options of Redmine's issue list: a label at the left, the field
  # at the right, one row each.
  def test_the_options_are_in_the_layout_of_redmine
    create_baseline("plan", Time.utc(2026, 1, 3), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-12" }

    assert_select "fieldset#options #list-definition > div", 2
    assert_select "#list-definition > div > div.field > label[for=basis_date]"
    assert_select "#list-definition > div > div.field > label[for=evmbaseline_id]"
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

  # The dialog is in the page (wrapped in .evm-page, so the plugin's CSS reaches it), not in the
  # sidebar any more.
  def test_the_explanation_is_in_the_page_itself
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select "div.evm-page dialog.evm-explanation-dialog", 1
    assert_select "#sidebar dialog", 0
  end
end
