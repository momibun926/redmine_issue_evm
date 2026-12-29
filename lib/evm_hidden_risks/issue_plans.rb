class EvmHiddenRisks
  # The plan that the issues are judged by: that of the baseline when one is used, otherwise
  # the start date, the due date and the estimated hours of the issues now.
  class IssuePlans
    # Constructor
    #
    # @param [Enumerable<Issue>] issues target issues of EVM
    # @param [Enumerable<EvmbaselineIssue>, nil] baselines issues of the selected baseline, nil for none.
    #   A baseline without issues is not used, as in the EVM values
    def initialize(issues, baselines)
      @issues = issues.to_a
      @baseline_plans = Array(baselines).index_by(&:issue_id)
      @version_dates = EvmVersionDueDates.of(@issues)
    end

    # The leaf issues of the plan (with a baseline, its issues only).
    #
    # @return [Array<Issue>] issues
    def leaves
      planned = @baseline_plans.empty? ? @issues : @issues.select { |issue| @baseline_plans.key?(issue.id) }
      planned.select(&:leaf?)
    end

    # @param [Issue] issue issue
    # @return [Date, nil] start date
    def start_date_of(issue)
      @baseline_plans[issue.id]&.start_date || issue.start_date
    end

    # @param [Issue] issue issue
    # @return [Date, nil] due date of the issue, or of its version
    def due_date_of(issue)
      @baseline_plans[issue.id]&.due_date || issue.due_date || @version_dates[issue.fixed_version_id]
    end

    # @param [Issue] issue issue
    # @return [Float] estimated hours (0.0 when not estimated)
    def hours_of(issue)
      (@baseline_plans[issue.id] || issue).estimated_hours.to_f
    end
  end
end
