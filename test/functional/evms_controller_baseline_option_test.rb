require File.expand_path("evm_functional_test_helper", __dir__)

# The baseline of the calculation on the main page. The option not to use the
# baselines is gone: a project that has baselines always uses one (the latest,
# or the one selected), a project without baselines uses none.
class EvmsControllerBaselineOptionTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
  end

  # A project that has baselines always uses one: the option not to use them is gone,
  # and its parameter (of an old link) is ignored.
  def test_the_old_option_not_to_use_the_baseline_is_ignored
    create_evm_setting
    latest = create_baseline("latest", Time.utc(2026, 1, 3), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 30.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", no_use_baseline: "1" }

    assert_equal latest.id, controller_ivar(:cfg_param)[:baseline_id]
    assert_not controller_ivar(:cfg_param).key?(:no_use_baseline)
    assert_not_nil controller_ivar(:project_evm).pv_baseline
  end

  def test_the_options_have_the_baselines_to_select
    create_evm_setting
    latest = create_baseline("latest", Time.utc(2026, 1, 3), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 30.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select "label[for=evmbaseline_id]", 1
    assert_select "select#evmbaseline_id:not([disabled]) option[selected][value=?]", latest.id.to_s
  end

  def test_without_baselines_there_is_nothing_to_select
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select "select#evmbaseline_id", 0
  end

  # Issue 1 is 50% done with 16h spent; issue 2 (closed, 4h spent) was added after the baseline.
  # The EV and the AC are of the work that the baseline planned, as BAC and PV.
  def test_the_ev_and_the_ac_are_of_the_issues_of_the_baseline
    create_evm_setting
    create_baseline("Plan", Time.utc(2026, 1, 1), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 30.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    evm = controller_ivar(:project_evm)
    assert_equal [30.0, 30.0, 15.0, 16.0], [evm.bac, evm.today_pv, evm.today_ev, evm.today_ac]
  end
end
