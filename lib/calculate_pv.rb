# Calculation PV class.
# PV spreads the estimated hours of each issue evenly over the working days
# from its start date to its due date. Used for the issues and for a baseline.
#
class CalculatePv < BaseCalculateEvm
  include EvmWorkingDays
  include EvmEarnedSchedule

  # start date (exclude basis date)
  attr_reader :start_date
  # due date (exclude basis date)
  attr_reader :due_date
  # state on basis date
  # overdue: basis date is overdue, before_plan: basis date is before start date
  attr_reader :state
  # Rest days: working days from the basis date to the due date (0 when overdue)
  attr_reader :rest_days

  # Constructor
  #
  # @param [Date] basis_date basis date.
  # @param [Array<Issue>, Array<EvmbaselineIssue>] issues issues or baseline issues for calculation of PV.
  # @param [String] region holiday region of the setting, used for the working days.
  # @param [Boolean] exclude_holiday whether the holidays are left out of the working days (setting)
  def initialize(basis_date, issues, region, exclude_holiday)
    super(basis_date)
    # region
    @region = region
    # exclude holiday
    @exclude_holiday = exclude_holiday
    # daily PV
    @daily = calculate_planned_value(issues)
    # planned start date
    @start_date = @daily.keys.min || @basis_date
    # planned due date
    @due_date = @daily.keys.max || @basis_date
    # state
    @state = check_state
    # basis date
    @daily[@basis_date] ||= 0.0
    # cumulative PV
    @cumulative = create_cumulative_evm(@daily)
    # Rest days
    @rest_days = @basis_date > @due_date ? 0 : amount_working_days(@basis_date, @due_date)
  end

  # Budget at completion (BAC)
  # Total estimate hours of issues.
  #
  # @return [Numeric] BAC
  def bac
    @cumulative.values.max
  end

  # Schedule at completion.
  # This is the original planned completion duration (days) of the project.
  #
  # @return [Numeric] SAC (days)
  def sac
    amount_working_days(start_date, due_date)
  end

  # Today's planned value
  #
  # @return [Numeric] cumulative PV on the basis date
  def today_value
    @cumulative[@basis_date]
  end

  # Actual Time (AT)
  # This is the duration from the beginning of the project to basis date.
  #
  # @param [Date] status_date project finished date or basis date.
  # @return [Integer] working days from the planned start date to the status date (both included)
  def today_at(status_date)
    amount_working_days(@start_date, status_date)
  end

  private

  # Calculate PV.
  #
  # @note If the due date has not been entered, we will use the due date of the version
  # @param [Array<Issue>, Array<EvmbaselineIssue>] issues target issues of EVM
  # @return [Hash] EVM hash. Key:Date, Value:PV of each days
  def calculate_planned_value(issues)
    temp_pv = {}
    issues = Array(issues)
    issues.each { |issue| issue.due_date ||= version_due_date(issue.fixed_version_id) }
    prepare_span_working_days(issues)
    issues.each { |issue| add_issue_planned_value(issue, temp_pv) }
    temp_pv
  end

  # The working days of the whole span of the issues, so that each issue takes
  # its own slice of them (see #issue_working_days): the issues of a project
  # share most of their days, and building the days of each issue again was
  # most of the time of this calculation.
  #
  # @param [Array] issues target issues of EVM, their due dates set
  def prepare_span_working_days(issues)
    from = issues.filter_map(&:start_date).min
    to = issues.filter_map(&:due_date).max
    return if from.nil? || to.nil? || to < from

    @span_days = working_days(from, to, @exclude_holiday, @region)
    @working_days_before = count_working_days_before(from, to)
  end

  # How many working days of the span are before each date of it (the day
  # after the span included, so that a slice reaches the last day).
  #
  # @param [Date] from first day of the span
  # @param [Date] to last day of the span
  # @return [Hash{Date => Integer}] position of each date in the working days of the span
  def count_working_days_before(from, to)
    position = 0
    (from..(to + 1)).to_h do |date|
      before = position
      position += 1 if @span_days[position] == date
      [date, before]
    end
  end

  # The working days of an issue, as #working_days gives them: its own slice of
  # the days of the span. As there, when no working day is left between the two
  # dates, every day between them is a working day.
  #
  # @param [Date] start_date start date of the issue
  # @param [Date] due_date due date of the issue
  # @return [Array<Date>] working days (empty when the due date is before the start date)
  def issue_working_days(start_date, due_date)
    return [] if due_date < start_date
    return working_days(start_date, due_date, @exclude_holiday, @region) if @working_days_before.nil?

    days = @span_days[@working_days_before[start_date]...@working_days_before[due_date + 1]]
    days.presence || (start_date..due_date).to_a
  end

  # Add planned value of an issue to each of its working days.
  #
  # @param [Issue] issue target issue, its due date set
  # @param [Hash] temp_pv PV hash. Key:Date, Value:PV of each days. It is updated.
  def add_issue_planned_value(issue, temp_pv)
    pv_days = issue_working_days(issue.start_date, issue.due_date)
    hours_per_day = issue_hours_per_day(issue.estimated_hours.to_f, pv_days.length)
    pv_days.each do |date|
      temp_pv[date] = add_daily_evm_value(temp_pv[date], hours_per_day)
    end
  end

  # Due date of a version, looked up once for each version.
  #
  # @param [Integer] version_id id of the version
  # @return [Date] due date of the version
  def version_due_date(version_id)
    @version_due_dates ||= {}
    @version_due_dates.fetch(version_id) do
      @version_due_dates[version_id] = Version.find(version_id).effective_date
    end
  end

  # Estimated time per day.
  #
  # @param [Numeric] estimated_hours estimated hours
  # @param [Integer] days number of working days
  # @return [Float] estimated hours per day
  def issue_hours_per_day(estimated_hours, days)
    (estimated_hours || 0.0) / days
  end

  # Amount of working days.
  #
  # @param [Date] start_date start date
  # @param [Date] end_date end date
  # @return [Integer] number of working days from the start date to the end date (both included)
  def amount_working_days(start_date, end_date)
    working_days(start_date, end_date, @exclude_holiday, @region).length
  end

  # State of the plan on the basis date.
  #
  # @return [Symbol] :overdue, :before_plan or :within_duration
  def check_state
    if @due_date < @basis_date
      :overdue
    elsif @basis_date < @start_date
      :before_plan
    else
      :within_duration
    end
  end
end
