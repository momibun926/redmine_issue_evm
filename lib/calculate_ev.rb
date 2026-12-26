# Calculation EV class.
# EV earns the estimated hours of each issue by the changes of its done ratio
# (and all of them on the date it was closed).
#
class CalculateEv < BaseCalculateEvm
  # the journals of the done ratio
  include EvIssueReader

  # first date with earned value (exclude basis date)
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
    @daily = calculate_earned_value(issues, @basis_date)
    # minimum start date
    # if no data, set basis date
    @min_date = @daily.keys.min || @basis_date
    # maximum due date
    # if no data, set basis date
    @max_date = @daily.keys.max || @basis_date
    # basis date
    @daily[@basis_date] ||= 0.0
    # cumulative EV
    @cumulative = create_cumulative_evm(@daily)
    @cumulative.reject! { |k, _v| @basis_date < k }
  end

  # Today's earned value
  #
  # @return [Numeric] EV value on basis date
  def today_value
    @cumulative[@basis_date]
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
    @journals_by_issue = ev_journals_by_issue(issues, @basis_date)
    issues.to_h { |issue| [issue.id, earned_value_of(issue)] }
  end

  # State on basis date
  #
  # @param [CalculatePv] calc_pv CalculatePv object
  # @return [Symbol] state of the project: :no_work, :progress or :finished
  def state(calc_pv = nil)
    # no issue
    return :no_work if @issue_count.zero?

    # cumulative EV on the basis date reaches BAC
    return :finished if calc_pv.present? && calc_pv.bac <= @cumulative[@basis_date]

    # basis date is before max ev date(latest finished issue)
    return :progress if @basis_date < @max_date

    # all issue is finished
    return :finished if @finished_issue_count == @issue_count

    :progress
  end

  private

  # EV of one issue until the basis date (see #earned_value_by_issue).
  #
  # @param [Issue] issue issue
  # @return [Float] hours
  def earned_value_of(issue)
    daily = if issue.closed? && issue.closed_on.nil?
              create_ev_from_journals(issue, @basis_date, {})
            else
              add_issue_earned_value(issue, @basis_date, {})
            end
    daily.sum(0.0) { |date, value| date <= @basis_date ? value : 0.0 }
  end

  # Calculate EV.
  # 1. closed issue
  # 2. progress issue (set done ratio)
  #
  # A parent issue earns nothing of its own here: its children are issues of
  # the calculation too and each of them earns its own estimated hours, so
  # crediting the parent with them again would count them twice.
  #
  # @param [Array<Issue>] issues target issues of EVM
  # @param [Date] basis_date basis date of option
  # @return [Hash] EV hash. Key:Date, Value:EV of each days
  def calculate_earned_value(issues, basis_date)
    temp_ev = {}
    @finished_issue_count = 0
    @issue_count = 0
    issues = Array(issues)
    @journals_by_issue = ev_journals_by_issue(issues, basis_date)
    issues.each do |issue|
      temp_ev = add_issue_earned_value(issue, basis_date, temp_ev)
      @issue_count += 1
    end
    temp_ev
  end

  # Add EV of an issue.
  #
  # @param [Issue] issue target issue
  # @param [Date] basis_date basis date of option
  # @param [Hash] temp_ev EV hash
  # @return [Hash] EV hash. Key:Date, Value:EV of each days
  def add_issue_earned_value(issue, basis_date, temp_ev)
    # 1.closed issue
    if issue.closed?
      add_closed_issue_earned_value(issue, basis_date, temp_ev)
    # 2. progress issue (set done ratio)
    elsif issue.done_ratio.positive?
      create_ev_from_journals(issue, basis_date, temp_ev)
    else
      temp_ev
    end
  end

  # Add EV of a closed issue, and count it as finished.
  #
  # @param [Issue] issue closed issue
  # @param [Date] basis_date basis date of option
  # @param [Hash] temp_ev EV hash
  # @return [Hash] EV hash. Key:Date, Value:EV of each days
  def add_closed_issue_earned_value(issue, basis_date, temp_ev)
    closed_dt = User.current.time_to_date(issue.closed_on)
    temp_ev = create_ev_from_journals(issue, basis_date, temp_ev, closed_dt)
    @finished_issue_count += 1
    temp_ev
  end

  # Add EV of an issue from the changes of its done ratio.
  #
  # @param [Issue] issue target issue record
  # @param [Date] basis_date basis date
  # @param [Hash] ev_hash EV hash. It is updated.
  # @param [Date, nil] closed_dt closed date of the issue (nil when it is not closed)
  # @return [Hash] EV hash. Key:Date, Value:EV of each days
  def create_ev_from_journals(issue, basis_date, ev_hash, closed_dt = nil)
    temp_ev = ev_hash
    journals = journals_of(issue, basis_date)
    if journals.present? || closed_dt.present?
      # Create date and ratio of journals
      daily_ratio = daily_done_ratio(journals, closed_dt)
      # create EV from ratio
      temp_ev = create_ev_from_ratio(hours_of(issue), temp_ev, daily_ratio)
    end
    temp_ev
  end

  # The hours that an issue earns: those of the baseline when the issue is in it.
  #
  # @param [Issue] issue issue
  # @return [Float] hours (0.0 when not estimated)
  def hours_of(issue)
    (@planned_hours || {}).fetch(issue.id) { issue.estimated_hours }.to_f
  end

  # Done ratio of each date, from the journals.
  #
  # @param [Array<DoneRatio>] jnls done ratio changes of the issue, oldest first
  # @param [Date, nil] closed_dt closed date of the issue (its ratio is 100)
  # @return [Hash{Date => Integer}] done ratio of each date
  def daily_done_ratio(jnls, closed_dt = nil)
    ratio_hash = {}
    jnls.each do |jnl|
      ratio_hash[User.current.time_to_date(jnl.created_on)] = jnl.ratio.to_i
    end
    # when closed date exist, ratio=100
    ratio_hash[closed_dt] = 100 unless closed_dt.nil?
    ratio_hash
  end

  # Add EV from the done ratio of each date: each date earns the estimated
  # hours times the rise of the ratio since the previous date.
  #
  # @param [Float] estimate_hours estimated hours of the issue
  # @param [Hash] ev_hash EV hash. It is updated.
  # @param [Hash{Date => Integer}] ratio_date_hash done ratio of each date
  # @return [Hash] EV hash
  def create_ev_from_ratio(estimate_hours, ev_hash, ratio_date_hash)
    temp = ev_hash
    before_ratio = 0
    ratio_date_hash.each do |k, v|
      ratio_dif = v - before_ratio
      temp[k] = add_daily_evm_value(temp[k],
                                    estimate_hours,
                                    ratio_dif)
      before_ratio = v
    end
    temp
  end
end
