# The delays and overruns that the totals of SV and CV can hide.
#
# SV and CV are sums over the issues, so an issue that is late is offset by
# one that is ahead, and an issue over its estimate by one under it: the
# totals can look good while a dangerous delay is there. This class counts
# those issues on their own, without offsetting them against the others.
#
# Everything is judged on the basis date. Only leaf issues are counted (a
# parent issue earns no EV of its own, see CalculateEv). When a baseline is
# selected, only its issues are counted, as in SV and CV, and their start date,
# due date and estimated hours are those of the baseline, as in the PV.
#
#   overdue         not finished, due before the basis date (an issue due on
#                   the basis date is not late yet): the estimated hours
#   not_started     not finished and not overdue, started on or before the
#                   basis date, but its status on the basis date is still the
#                   default status of its tracker: the estimated hours
#   overrun_closed  finished, with more spent time than its estimate:
#                   the hours over the estimate
#   overrun_open    not finished, with more spent time than its estimate
#                   already: the hours over the estimate
#
# An issue is finished when it was closed on or before the basis date, or
# its done ratio is 100%. A closed issue without the date it was closed (its
# status was made a closed one afterwards, or it was imported) is finished.
#
# The pages of the issues (EvmincompletesController, EvmoverrunsController)
# list the issues of the groups from this class too, so that the counts of
# the cards and of the lists are always the same.
class EvmHiddenRisks
  # The issues of a group, their count and their hours
  class Group
    # @return [Integer] count of the issues
    attr_reader :count
    # @return [Float] hours of the issues (estimated hours, or hours over the estimate)
    attr_reader :hours
    # @return [Array<Issue>] the issues, in the order they were added
    attr_reader :issues

    # An empty group.
    def initialize
      @count = 0
      @hours = 0.0
      @issues = []
    end

    # Add an issue.
    #
    # @param [Numeric] hours hours of the issue
    # @param [Issue] issue the issue
    def add(hours, issue)
      @count += 1
      @hours += hours
      @issues << issue
    end

    # @return [Boolean] true when the group has an issue
    def any?
      @count.positive?
    end
  end

  # The groups: those of SV first, then those of CV
  GROUPS = %i[overdue not_started overrun_closed overrun_open].freeze
  # The groups shown on the card of each indicator
  GROUPS_OF = { sv: %i[overdue not_started], cv: %i[overrun_closed overrun_open] }.freeze

  attr_reader(*GROUPS)

  # Constructor
  #
  # @param [Enumerable<Issue>] issues target issues of EVM (see IssueDataFetcher#evm_issues)
  # @param [Enumerable<EvmbaselineIssue>, nil] baselines issues of the selected baseline, nil for none.
  #   A baseline without issues is not used, as in the EVM values
  # @param [Date] basis_date basis date
  def initialize(issues, baselines, basis_date)
    @basis_date = basis_date
    @baseline_plans = Array(baselines).index_by(&:issue_id)
    planned = @baseline_plans.empty? ? issues : issues.select { |issue| @baseline_plans.key?(issue.id) }
    leaves = planned.select(&:leaf?)
    ActiveRecord::Associations::Preloader.new(records: leaves, associations: %i[status tracker]).call if leaves.any?
    GROUPS.each { |group| instance_variable_set(:"@#{group}", Group.new) }
    count_delays(leaves)
    count_overruns(leaves)
  end

  # Spent time of an issue until the basis date.
  #
  # @param [Issue] issue issue
  # @return [Float] hours
  def spent_hours_of(issue)
    @spent.fetch(issue.id, 0.0).to_f
  end

  # The groups of an indicator.
  #
  # @param [Symbol] indicator :sv or :cv
  # @return [Hash{Symbol => Group}] group name => group, empty for other indicators
  def groups_of(indicator)
    GROUPS_OF.fetch(indicator, []).index_with { |group| public_send(group) }
  end

  private

  # Count the overdue issues and the issues not started.
  #
  # @param [Array<Issue>] leaves leaf issues
  def count_delays(leaves)
    open = leaves.reject { |issue| finished?(issue) }
    overdue, rest = open.partition { |issue| overdue?(issue) }
    count_overdue(overdue)
    count_not_started(sorted_by(rest.select { |issue| started?(issue) }) { |issue| start_date_of(issue) })
  end

  # Count the overdue issues, the oldest due date first.
  #
  # @param [Array<Issue>] overdue issues due before the basis date, not finished
  def count_overdue(overdue)
    sorted_by(overdue) { |issue| due_date_of(issue) }.each { |issue| @overdue.add(planned_hours_of(issue), issue) }
  end

  # The issues in the order of a date of their plan, the oldest first (then by id).
  #
  # @param [Array<Issue>] issues issues
  # @yieldparam [Issue] issue issue
  # @yieldreturn [Date] the date of the issue
  # @return [Array<Issue>] sorted issues
  def sorted_by(issues)
    issues.sort_by { |issue| [yield(issue), issue.id] }
  end

  # Count the issues that are past their start date but still have the default status of their tracker.
  #
  # @param [Array<Issue>] started issues that start on or before the basis date, not finished
  def count_not_started(started)
    statuses = statuses_on_basis_date(started)
    started.each do |issue|
      @not_started.add(planned_hours_of(issue), issue) if statuses[issue.id] == issue.tracker&.default_status_id
    end
  end

  # @param [Issue] issue issue
  # @return [Boolean] true when the issue is due before the basis date
  def overdue?(issue)
    due = due_date_of(issue)
    due.present? && due < @basis_date
  end

  # @param [Issue] issue issue
  # @return [Boolean] true when the issue starts on or before the basis date
  def started?(issue)
    start = start_date_of(issue)
    start.present? && start <= @basis_date
  end

  # Count the issues with more spent time than their estimate.
  #
  # @param [Array<Issue>] leaves leaf issues
  def count_overruns(leaves)
    @spent = spent_hours_by_issue(leaves.map(&:id))
    leaves.sort_by(&:id).each do |issue|
      over = spent_hours_of(issue) - planned_hours_of(issue)
      next unless over.positive?

      (finished?(issue) ? @overrun_closed : @overrun_open).add(over, issue)
    end
  end

  # Finished on the basis date: closed on or before the basis date (or closed
  # without the date), or done 100%.
  #
  # @param [Issue] issue issue
  # @return [Boolean] true when finished
  def finished?(issue)
    closed = issue.closed? && (issue.closed_on.nil? || issue.closed_on <= @basis_date.end_of_day)
    closed || issue.done_ratio.to_i >= 100
  end

  # Start date of an issue (of the baseline when one is used).
  #
  # @param [Issue] issue issue
  # @return [Date, nil] start date
  def start_date_of(issue)
    @baseline_plans[issue.id]&.start_date || issue.start_date
  end

  # Due date of an issue (of the baseline when one is used), or of its version.
  #
  # @param [Issue] issue issue
  # @return [Date, nil] due date
  def due_date_of(issue)
    plan = @baseline_plans[issue.id]
    return plan.due_date if plan&.due_date

    issue.due_date || version_due_date(issue.fixed_version_id)
  end

  # Estimated hours of an issue (of the baseline when one is used).
  #
  # @param [Issue] issue issue
  # @return [Float] hours (0.0 when not estimated)
  def planned_hours_of(issue)
    plan = @baseline_plans[issue.id]
    (plan ? plan.estimated_hours : issue.estimated_hours).to_f
  end

  # Due date of a version, looked up once for each version.
  #
  # @param [Integer, nil] version_id id of the version
  # @return [Date, nil] due date (nil without a version or its due date)
  def version_due_date(version_id)
    return nil if version_id.nil?

    @version_due_dates ||= {}
    @version_due_dates.fetch(version_id) do
      @version_due_dates[version_id] = Version.find_by(id: version_id)&.effective_date
    end
  end

  # Spent time of each issue until the basis date, in one query.
  #
  # @param [Array<Integer>] issue_ids ids of the issues
  # @return [Hash{Integer => Float}] issue id => hours
  def spent_hours_by_issue(issue_ids)
    return {} if issue_ids.empty?

    TimeEntry.where(issue_id: issue_ids, spent_on: ..@basis_date).group(:issue_id).sum(:hours)
  end

  # The status of each issue on the basis date: the status before the first
  # change of the status after the basis date, or the status now when it has
  # not changed since. One query.
  #
  # @param [Array<Issue>] issues issues
  # @return [Hash{Integer => Integer}] issue id => status id
  def statuses_on_basis_date(issues)
    statuses = issues.to_h { |issue| [issue.id, issue.status_id] }
    status_changes_after_basis_date(statuses.keys).each do |issue_id, old_value|
      statuses[issue_id] = old_value.to_i
    end
    statuses
  end

  # The first change of the status of each issue after the basis date.
  #
  # @param [Array<Integer>] issue_ids ids of the issues
  # @return [Hash{Integer => String}] issue id => the status before the change
  def status_changes_after_basis_date(issue_ids)
    return {} if issue_ids.empty?

    rows = Journal.where(journalized_type: "Issue", journalized_id: issue_ids,
                         journal_details: { property: "attr", prop_key: "status_id" }).
             where("journals.created_on > ?", @basis_date.end_of_day).
             joins(:details).
             order("journals.created_on", "journals.id").
             pluck(Arel.sql("journals.journalized_id"), Arel.sql("journal_details.old_value"))
    rows.each_with_object({}) { |(issue_id, old_value), first| first[issue_id] ||= old_value }
  end
end
