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
# its done ratio on the basis date is 100%. A closed issue without the date it was closed (its
# status was made a closed one afterwards, or it was imported) is finished.
#
# The pages of the issues (EvmincompletesController, EvmoverrunsController)
# list the issues of the groups from this class too, so that the counts of
# the cards and of the lists are always the same.
class EvmHiddenRisks
  include EvmHoursPrecision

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

  # Constructor
  #
  # @param [Enumerable<Issue>] issues target issues of EVM (see IssueDataFetcher#evm_issues;
  #   with a baseline, #planned_issues)
  # @param [Enumerable<EvmbaselineIssue>, nil] baselines issues of the selected baseline, nil for none
  #   (see IssuePlans)
  # @param [Date] basis_date basis date
  def initialize(issues, baselines, basis_date)
    @basis_date = basis_date
    @groups = GROUPS.index_with { Group.new }
    @plans = IssuePlans.new(issues, baselines)
    leaves = @plans.leaves
    ActiveRecord::Associations::Preloader.new(records: leaves, associations: %i[status tracker]).call if leaves.any?
    @done_ratios = StatusHistory.done_ratios_on(leaves, basis_date)
    count_delays(leaves)
    count_overruns(leaves)
  end

  # @return [Group] the group of the overdue issues, and so on for each of GROUPS
  GROUPS.each { |name| define_method(name) { @groups[name] } }

  # The groups of an indicator.
  #
  # @param [Symbol] indicator :sv or :cv
  # @return [Hash{Symbol => Group}] group name => group, empty for other indicators
  def groups_of(indicator)
    @groups.slice(*GROUPS_OF[indicator])
  end

  private

  # Count the overdue issues and the issues not started, each the oldest date first.
  #
  # @param [Array<Issue>] leaves leaf issues
  def count_delays(leaves)
    overdue, rest = leaves.reject { |issue| finished?(issue) }.partition { |issue| overdue?(issue) }
    add_issues(:overdue, sorted_by(overdue) { |issue| @plans.due_date_of(issue) })
    add_issues(:not_started, sorted_by(not_started_of(rest)) { |issue| @plans.start_date_of(issue) })
  end

  # Add issues to a group, with their estimated hours.
  #
  # @param [Symbol] name name of the group
  # @param [Array<Issue>] issues issues
  def add_issues(name, issues)
    issues.each { |issue| @groups[name].add(@plans.hours_of(issue), issue) }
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

  # The issues that are past their start date but still have the default status of their tracker.
  #
  # @param [Array<Issue>] issues issues not finished and not overdue
  # @return [Array<Issue>] issues not started
  def not_started_of(issues)
    started = issues.select { |issue| started?(issue) }
    statuses = StatusHistory.statuses_on(started, @basis_date)
    started.select { |issue| statuses[issue.id] == issue.tracker&.default_status_id }
  end

  # @param [Issue] issue issue
  # @return [Boolean] true when the issue is due before the basis date
  def overdue?(issue)
    due = @plans.due_date_of(issue)
    due.present? && due < @basis_date
  end

  # @param [Issue] issue issue
  # @return [Boolean] true when the issue starts on or before the basis date
  def started?(issue)
    start = @plans.start_date_of(issue)
    start.present? && start <= @basis_date
  end

  # Count the issues with more spent time than their estimate, in the order of their ids.
  # The sum of the spent time is not exact (0.1 + 0.2 is over 0.3): only the error is not over.
  #
  # @param [Array<Issue>] leaves leaf issues
  def count_overruns(leaves)
    spent = EvmSpentHours.by_issue(leaves.map(&:id), @basis_date)
    leaves.sort_by(&:id).each do |issue|
      over = spent.fetch(issue.id, 0.0).to_f - @plans.hours_of(issue)
      @groups[finished?(issue) ? :overrun_closed : :overrun_open].add(over, issue) if comparable_hours(over).positive?
    end
  end

  # Finished on the basis date: closed on or before the basis date (or closed
  # without the date), or done 100% on the basis date.
  #
  # @param [Issue] issue issue
  # @return [Boolean] true when finished
  def finished?(issue)
    closed = issue.closed? && (issue.closed_on.nil? || issue.closed_on <= end_of_basis_date)
    closed || @done_ratios.fetch(issue.id) >= 100
  end

  # The last moment of the basis date, made once: it is compared with every closed issue.
  #
  # @return [Time, ActiveSupport::TimeWithZone] time (see EvmDayEnd)
  def end_of_basis_date
    @end_of_basis_date ||= EvmDayEnd.of(@basis_date)
  end
end
