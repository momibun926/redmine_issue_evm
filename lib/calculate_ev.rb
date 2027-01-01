# Calculation EV class.
# EV earns the estimated hours of each issue by the changes of its done ratio
# (and all of them on the date it was closed). The done ratio the issue was
# created with is earned on the date it was created.
#
class CalculateEv < BaseCalculateEvm
  # the journals of the done ratio, and the done ratio of each date
  include EvIssueReader
  include EvDoneRatios
  include EvmHoursPrecision

  # first date of a change of the done ratio or of a close (the basis date
  # without one). The ratios of the creation dates are not counted: an old issue
  # would stretch the chart and the CSV (see #show_from).
  attr_reader :min_date
  # last date with earned value (exclude basis date)
  attr_reader :max_date

  # Constructor
  #
  # @param [Date] basis_date basis date.
  # @param [Array<Issue>] issues issues for calculation of EV.
  # @param [Hash{Integer => Numeric}, nil] planned_hours issue id => estimated hours in the baseline,
  #   nil without a baseline. With it, only the issues of the baseline are counted, and they earn
  #   the hours of the baseline, so that the EV is measured against the same plan as BAC and PV.
  def initialize(basis_date, issues, planned_hours = nil)
    super(basis_date)
    @planned_hours = planned_hours
    issues = Array(issues).select { |issue| planned_hours.key?(issue.id) } if planned_hours
    # daily EV
    @daily = calculate_earned_value(issues)
    # first date (see #min_date)
    @min_date = @first_activity_date || @basis_date
    # last date with EV. if no data, set basis date
    @max_date = @daily.keys.max || @basis_date
    # basis date
    @daily[@basis_date] ||= 0.0
    # cumulative EV
    @cumulative = create_cumulative_evm(@daily)
    @cumulative.reject! { |k, _v| @basis_date < k }
  end

  # EV of each issue on the basis date: what the issue adds to the total of
  # this class, one issue at a time (the issue lists of the pages show it).
  # An issue that is not a target of EVM (the excluded ones) has its EV too. A
  # closed issue without the date it was closed counts its done ratio only.
  # An issue that is not in the baseline earns its own estimated hours here.
  #
  # @param [Array<Issue>] issues issues
  # @return [Hash{Integer => Float}] issue id => EV in hours
  def earned_value_by_issue(issues)
    @journals_by_issue = ev_journals_by_issue(issues)
    issues.to_h { |issue| [issue.id, earned_value_of(issue)] }
  end

  # The first date on which the cumulative EV reached BAC (EV can be below it
  # again on the basis date, see #state).
  #
  # @param [Numeric] bac BAC
  # @return [Date, nil] date. nil when it was not reached until the basis date.
  def reached_date(bac)
    @cumulative.find { |_date, value| reached?(value, bac) }&.first
  end

  # State on basis date
  #
  # @param [CalculatePv] calc_pv CalculatePv object
  # @return [Symbol] state of the project: :no_work, :progress or :finished
  def state(calc_pv = nil)
    # no issue
    return :no_work if @issue_count.zero?

    # cumulative EV on the basis date reaches BAC
    return :finished if calc_pv.present? && reached?(today_value, calc_pv.bac)

    # basis date is before max ev date(latest finished issue)
    return :progress if @basis_date < @max_date

    # all issue is finished
    return :finished if @finished_issue_count == @issue_count

    :progress
  end

  private

  # Whether a cumulative EV has reached BAC. A plan of 0 hours (BAC is 0) is not
  # reached by any EV.
  #
  # @param [Numeric] value cumulative EV
  # @param [Numeric] bac BAC
  # @return [Boolean]
  def reached?(value, bac)
    goal = comparable_hours(bac)
    goal.positive? && goal <= comparable_hours(value)
  end

  # EV of one issue until the basis date (see #earned_value_by_issue).
  #
  # @param [Issue] issue issue
  # @return [Float] hours
  def earned_value_of(issue)
    daily = if issue.closed? && issue.closed_on.nil?
              add_ev_of_done_ratios(issue, {})
            else
              add_issue_earned_value(issue, {})
            end
    daily.sum(0.0) { |date, value| date <= @basis_date ? value : 0.0 }
  end

  # Calculate EV.
  # 1. closed issue
  # 2. open issue (by its done ratio)
  #
  # A parent issue does not earn the hours of its children: they are issues of
  # the calculation too and each of them earns its own estimated hours, so
  # crediting the parent with them again would count them twice. The estimated
  # hours of the parent itself (it should have none) are earned as those of
  # any other issue, by its own done ratio.
  #
  # @param [Array<Issue>] issues target issues of EVM
  # @return [Hash] EV hash. Key:Date, Value:EV of each days
  def calculate_earned_value(issues)
    temp_ev = {}
    @finished_issue_count = 0
    @issue_count = 0
    issues = Array(issues)
    @journals_by_issue = ev_journals_by_issue(issues)
    issues.each do |issue|
      temp_ev = add_issue_earned_value(issue, temp_ev)
      @issue_count += 1
    end
    temp_ev
  end

  # Add EV of an issue.
  #
  # @param [Issue] issue target issue
  # @param [Hash] temp_ev EV hash
  # @return [Hash] EV hash. Key:Date, Value:EV of each days
  def add_issue_earned_value(issue, temp_ev)
    # 1.closed issue
    if issue.closed?
      add_closed_issue_earned_value(issue, temp_ev)
    # 2. open issue: by its done ratio and the changes of it
    elsif issue.done_ratio.positive? || !issue.done_ratio_derived?
      add_ev_of_done_ratios(issue, temp_ev)
    else
      # a parent whose done ratio comes from its children has none of its own
      temp_ev
    end
  end

  # Add EV of a closed issue, and count it as finished.
  #
  # @param [Issue] issue closed issue
  # @param [Hash] temp_ev EV hash
  # @return [Hash] EV hash. Key:Date, Value:EV of each days
  def add_closed_issue_earned_value(issue, temp_ev)
    closed_dt = User.current.time_to_date(issue.closed_on)
    temp_ev = add_ev_of_done_ratios(issue, temp_ev, closed_dt)
    @finished_issue_count += 1
    temp_ev
  end

  # Add EV of an issue from its done ratio of each date: the one it was created
  # with, then the changes until the basis date.
  #
  # @param [Issue] issue target issue record
  # @param [Hash] ev_hash EV hash. It is updated.
  # @param [Date, nil] closed_dt closed date of the issue (nil when it is not closed)
  # @return [Hash] EV hash. Key:Date, Value:EV of each days
  def add_ev_of_done_ratios(issue, ev_hash, closed_dt = nil)
    changes = changed_done_ratio(issue, closed_dt)
    # for #min_date
    @first_activity_date = [@first_activity_date, changes.keys.min].compact.min
    add_ev_of_ratio_changes(hours_of(issue), ev_hash, initial_done_ratio(issue).merge(changes))
  end

  # The hours that an issue earns: those of the baseline when the issue is in it.
  #
  # @param [Issue] issue issue
  # @return [Float] hours (0.0 when not estimated)
  def hours_of(issue)
    (@planned_hours || {}).fetch(issue.id) { issue.estimated_hours }.to_f
  end

  # Add EV from the done ratio of each date: each date earns the estimated
  # hours times the rise of the ratio since the previous date.
  #
  # @param [Float] estimate_hours estimated hours of the issue
  # @param [Hash] ev_hash EV hash. It is updated.
  # @param [Hash{Date => Integer}] ratio_date_hash done ratio of each date
  # @return [Hash] EV hash
  def add_ev_of_ratio_changes(estimate_hours, ev_hash, ratio_date_hash)
    before_ratio = 0
    ratio_date_hash.each do |date, ratio|
      ev_hash[date] = add_daily_evm_value(ev_hash[date], estimate_hours, ratio - before_ratio)
      before_ratio = ratio
    end
    ev_hash
  end
end
