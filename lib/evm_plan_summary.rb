# The period and the BAC of the plan of issues, as CalculatePv takes them,
# without spreading the PV over the days (the page of a new baseline).
class EvmPlanSummary
  include EvmPlanPeriod

  # planned start date and due date (nil without issues)
  attr_reader :start_date, :due_date
  # estimated hours of the plan, to 0.1 hour
  attr_reader :bac

  # @param [Array<Issue>] issues target issues of EVM
  def initialize(issues)
    @version_due_dates = EvmVersionDueDates.of(issues)
    planned = issues_of_the_period(issues)
    @start_date, @due_date = plan_period(planned)
    @bac = planned.sum(0.0) { |issue| issue.estimated_hours.to_f }.round(1)
  end
end
