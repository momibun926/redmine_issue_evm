# The issues a plan is made of and its period, for CalculatePv and
# EvmPlanSummary. It uses their instance variables @basis_date (the period of
# no issues) and @version_due_dates.
module EvmPlanPeriod
  private

  # The issues the plan is made of: those with estimated hours, so that an
  # issue without them does not move the start or the end of the plan. All of
  # them when none has hours.
  #
  # @param [Array<Issue>, Array<EvmbaselineIssue>] issues target issues of EVM
  # @return [Array] issues whose due date is not before their start date
  def issues_of_the_period(issues)
    dated = issues.select do |issue|
      due = due_date_of(issue)
      issue.start_date && due && issue.start_date <= due
    end
    dated.select { |issue| issue.estimated_hours.to_f.positive? }.presence || dated
  end

  # @param [Array] planned issues of the plan
  # @return [Array<Date>] planned start date and due date (the basis date without issues)
  def plan_period(planned)
    [planned.map(&:start_date).min || @basis_date,
     planned.map { |issue| due_date_of(issue) }.max || @basis_date]
  end

  # Due date of an issue: its own, or that of its version.
  #
  # @param [Issue, EvmbaselineIssue] issue target issue
  # @return [Date] due date
  def due_date_of(issue)
    issue.due_date || @version_due_dates[issue.fixed_version_id]
  end
end
