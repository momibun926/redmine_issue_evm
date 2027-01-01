require File.expand_path("evm_calculation_test_helper", __dir__)

# When a project is finished: the finished date and the state of plans of 0 hours
# and of very few hours.
class CalculateEvmFinishedTest < ActiveSupport::TestCase
  include EvmCalculationBuilder

  def test_a_plan_of_0_hours_is_not_finished_by_its_ev
    evm = build_evm([january_issue(nil)], Date.new(2026, 1, 6))

    assert_nil evm.finished_date
    assert_equal :progress, evm.project_state.first
    assert_equal Date.new(2026, 1, 9), evm.forecast_finish_date
  end

  def test_a_plan_of_0_hours_is_finished_when_all_its_issues_are_closed
    evm = build_evm([january_issue(nil, ratio: 100, closed_on: Time.utc(2026, 1, 5, 3))], Date.new(2026, 1, 6))

    assert_equal [:finished], evm.project_state
    assert_nil evm.finished_date
  end

  def test_a_plan_of_less_than_0_05_hours_is_not_finished_without_ev
    evm = build_evm([january_issue(0.04)], Date.new(2026, 1, 6))

    assert_nil evm.finished_date
  end
end
