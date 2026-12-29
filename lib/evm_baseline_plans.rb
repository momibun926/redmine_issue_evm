# The plan of issues in a baseline, and how the issue lists show it next to the plan now
# ("baseline -> now"). Used by the page of the differences from the baseline and by the pages
# of the issues that the totals of SV and CV can hide.
module EvmBaselinePlans
  # What the plan of an issue is: the attributes of an issue, and of an issue of a baseline
  ATTRIBUTES = %i[start_date due_date estimated_hours].freeze

  module_function

  # The plan of an issue.
  #
  # @param [Issue, EvmbaselineIssue] record an issue, or the issue of a baseline
  # @return [Hash] start_date, due_date and estimated_hours
  def plan_of(record)
    ATTRIBUTES.index_with { |attribute| record.public_send(attribute) }
  end

  # The plans in the baseline as the lists show them.
  #
  # The baseline holds the due date of the version for an issue without one of its own,
  # while the column of the due date shows the own date of the issue. That is not a
  # difference: the date of the version is shown only when it has changed since.
  #
  # @param [Array<Issue>] issues issues of a list
  # @param [Hash{Integer => Hash}] plans issue id => plan in the baseline
  # @return [Hash{Integer => Hash}] issue id => plan, of the issues in the baseline
  #   (with version_due_date when the date of the version is to be shown)
  def shown(issues, plans)
    version_dates = EvmVersionDueDates.of(issues)
    issues.select { |issue| plans.key?(issue.id) }.to_h do |issue|
      plan = plans[issue.id]
      [issue.id, issue.due_date ? plan : with_version_date(plan, version_dates[issue.fixed_version_id])]
    end
  end

  # The plan of an issue without a due date of its own (see #shown).
  #
  # @param [Hash] plan plan in the baseline
  # @param [Date, nil] version_date due date of the version now
  # @return [Hash] plan
  def with_version_date(plan, version_date)
    plan[:due_date] == version_date ? plan.merge(due_date: nil) : plan.merge(version_due_date: version_date)
  end
end
