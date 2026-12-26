require File.expand_path("../../functional/evm_functional_test_helper", __dir__)

# EvmIssueListValues: the EV and the AC of each issue of the lists.
#
# The scenario project (see EvmFunctionalTestSupport):
#   issue 1  40h, 50% done on 2026-01-07, 8h spent on 01-06 and on 01-07
#   issue 2  20h, closed on 2026-01-14, 4h spent on 01-13
class EvmIssueListValuesTest < ActiveSupport::TestCase
  include EvmFunctionalTestSupport

  def setup
    User.current = User.find(2)
    @project = create_evm_scenario_project
  end

  def test_the_ev_of_the_issues_adds_up_to_the_ev_of_the_calculation
    %w[2026-01-06 2026-01-07 2026-01-13 2026-01-20].map(&:to_date).each do |date|
      values = values_on(date)
      total = CalculateEv.new(date, Issue.where(project_id: @project.id).to_a).today_value

      assert_in_delta total, [@issue1, @issue2].sum { |issue| values.earned_value_of(issue) }, 0.001, date.to_s
    end
  end

  # Issue 1: 50% of the 30h of the baseline. Issue 2 is not in it: its own 20h.
  def test_an_issue_of_the_baseline_earns_the_hours_of_the_baseline
    values = EvmIssueListValues.new([@issue1, @issue2].map(&:reload), Date.new(2026, 1, 20),
                                    baseline_plans: { @issue1.id => { estimated_hours: 30.0 } })

    assert_equal([15.0, 20.0], [@issue1, @issue2].map { |issue| values.earned_value_of(issue) })
  end

  def test_the_spent_hours_until_the_basis_date
    values = values_on(Date.new(2026, 1, 6))

    assert_in_delta 8.0, values.spent_hours_of(@issue1)
    assert_in_delta 0.0, values.spent_hours_of(@issue2)
  end

  # Such an issue can be among the excluded ones (imported, for example).
  def test_a_closed_issue_without_the_date_it_was_closed
    update_issue_columns(@issue2, closed_on: nil)

    assert_in_delta 0.0, values_on(Date.new(2026, 1, 20)).earned_value_of(@issue2.reload)
  end

  private

  def values_on(date)
    EvmIssueListValues.new(Issue.where(id: [@issue1.id, @issue2.id]).to_a, date)
  end
end
