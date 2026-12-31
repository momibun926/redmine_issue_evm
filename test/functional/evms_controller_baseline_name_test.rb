require File.expand_path("evm_functional_test_helper", __dir__)

# The name of the baseline in use is shown beside the title of the main EVM page, "none" when no
# baseline is used. The tabs do not repeat it.
class EvmsControllerBaselineNameTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
    @plans = [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]]
  end

  def test_the_name_of_the_selected_baseline_is_shown_beside_the_title
    old = create_baseline("old plan", Time.utc(2026, 1, 1), @plans)
    create_baseline("latest plan", Time.utc(2026, 1, 3), @plans)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", evmbaseline_id: old.id }

    assert_baseline_name "old plan"
  end

  def test_the_latest_baseline_is_shown_when_none_is_selected
    create_baseline("old plan", Time.utc(2026, 1, 1), @plans)
    create_baseline("latest plan", Time.utc(2026, 1, 3), @plans)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_baseline_name "latest plan"
  end

  def test_none_is_shown_when_the_project_has_no_baseline
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_baseline_name I18n.t(:label_baseline_none)
  end

  # There is no option to leave the baselines out: the parameter of an old link is ignored.
  def test_the_latest_baseline_is_used_even_with_the_old_option_not_to_use_it
    create_baseline("latest plan", Time.utc(2026, 1, 3), @plans)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", no_use_baseline: "1" }

    assert_baseline_name "latest plan"
  end

  def test_the_name_is_shown_in_the_language_of_the_user
    User.find(2).update!(language: "ja")

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select "h2 .evm-basis-baseline", text: "ベースライン: なし"
  end

  private

  def assert_baseline_name(name)
    assert_select "h2 .evm-basis-baseline strong", text: name
    assert_select "div.tab-wrap", text: /#{Regexp.escape(name)}/, count: 0
  end
end
