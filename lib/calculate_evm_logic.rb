# Calculation EVM module
module CalculateEvmLogic
  # Calculation EVM class.
  # Calculate EVM and create data for chart
  class CalculateEvm
    include EvmWorkingDays
    include PerformanceIndicators
    include CompletionForecast
    include CsvExport

    # Basis date
    attr_reader :basis_date
    # calculation PV class object, basis
    attr_reader :pv
    # calculation PV(actual) class object
    attr_reader :pv_actual
    # calculation PV(baseline) class object
    attr_reader :pv_baseline
    # calculation EV class object
    attr_reader :ev
    # calculation AC class object
    attr_reader :ac
    # whether the forecast is shown (false when the project is finished)
    attr_reader :forecast
    # caption of the calculation, shown on the breakdown pages (version, tracker, assignee)
    attr_accessor :description
    # project finished date
    attr_reader :finished_date
    # Project status: state of EV, and of PV unless EV is :finished
    attr_reader :project_state

    # Constructor
    #
    # @param [Array<EvmbaselineIssue>, nil] baselines issues of the selected baseline (nil when none).
    #   Empty: a baseline is selected, but it plans none of the issues (BAC, PV and EV are 0).
    #   The EV counts the issues of the baseline only, with its estimated hours.
    # @param [Array<Issue>] issues target issues: those with the dates of a plan
    # @param [Hash{Date => Numeric}] costs spent time of each date (with a baseline, of its issues only).
    # @param [Hash] options calculationEVM options.
    # @option options [Numeric] working_hours hours per day.
    # @option options [Date] basis_date basis date.
    # @option options [Boolean] forecast forecast of option.
    # @option options [String] etc_method etc method of option.
    # @option options [Boolean] exclude_holiday Exclude holiday when calculate PV.
    # @option options [String] region holiday region.
    # @option options [Array<Issue>] ev_issues with a baseline, the issues that the EV is of
    #   (those of the baseline, with or without dates now); #issues when not given.
    def initialize(baselines, issues, costs, options = {})
      assign_options(options)
      calculate_ev_ac_pv(baselines, issues, costs)
      # Finished date is set when project is finished
      # (work that the baseline did not plan has no BAC to reach)
      unplanned = !baselines.nil? && baselines.empty?
      @finished_date = check_finished_date(@ev, @pv) unless unplanned
      # Forecast is invalid when project is finished, or without a plan
      @forecast = false if unplanned || @finished_date.present?
      # project state, EV and PV
      ev_state = @ev.state(@pv)
      @project_state = [ev_state]
      @project_state << @pv.state if ev_state != :finished
    end

    # Budget at completion.
    # Total estimated hours of the issues (of the baseline when it is selected).
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric] BAC
    def bac(hours = 1)
      bac = @pv.bac / hours
      bac.round(1)
    end

    # Schedule at completion.
    # This is the original planned completion duration (days) of the project.
    #
    # @return [Numeric] SAC (working days)
    def sac
      sac = @pv.sac
      sac.round(1)
    end

    # CompleteEV
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric] EV / BAC * 100 (percent)
    def complete_ev(hours = 1)
      complete_ev = bac(hours).zero? ? 0.0 : (today_ev(hours) / bac(hours)) * 100.0
      complete_ev.round(1)
    end

    # Planned value
    # The work scheduled to be completed by a specified date.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric] PV on basis date
    def today_pv(hours = 1)
      pv = @pv.today_value / hours
      pv.round(1)
    end

    # Earned value
    # The work actually completed by the specified date.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric] EV on basis date
    def today_ev(hours = 1)
      ev = @ev.today_value / hours
      ev.round(1)
    end

    # Actual cost
    # The costs actually incurred for the work completed by the specified date.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric] AC on basis date
    def today_ac(hours = 1)
      ac = @ac.today_value / hours
      ac.round(1)
    end

    # Schedule variance
    # How much ahead or behind the schedule a project is running.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric] EV - PV on basis date
    def today_sv(hours = 1)
      sv = today_ev(hours) - today_pv(hours)
      sv.round(1)
    end

    # Cost variance
    # Cost Variance (CV) is a very important factor to measure project performance.
    # CV indicates how much over - or under-budget the project is.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric] EV - AC on basis date
    def today_cv(hours = 1)
      cv = today_ev(hours) - today_ac(hours)
      cv.round(1)
    end

    # Check finished date
    # The first date on which the cumulative EV reaches BAC of PV (actual or baseline).
    #
    # @param [CalculateEv] calc_ev EV class
    # @param [CalculatePv] calc_pv PV class
    # @return [Date, nil] project finished date, nil is not finished.
    def check_finished_date(calc_ev, calc_pv)
      bac = calc_pv.bac.round(1)
      calc_ev.cumulative.select { |_k, v| bac <= v }.keys.min
    end

    private

    # Set the calculation options.
    #
    # @param [Hash] options calculationEVM options. See #initialize.
    def assign_options(options)
      @working_hours = options[:working_hours]
      @basis_date = options[:basis_date].to_date
      @forecast = options[:forecast]
      @etc_method = options[:etc_method]
      @exclude_holiday = options[:exclude_holiday]
      @region = options[:region]
      @ev_issues = options[:ev_issues]
    end

    # Calculate EV, AC and PV (actual, and baseline when it is selected).
    #
    # @param [Array<EvmbaselineIssue>, nil] baselines issues of the selected baseline.
    # @param [Array<Issue>] issues target issues
    # @param [Hash{Date => Numeric}] costs spent time of each date.
    def calculate_ev_ac_pv(baselines, issues, costs)
      # EV
      planned_hours = baselines&.to_h { |row| [row.issue_id, row.estimated_hours] }
      @ev = CalculateEv.new(@basis_date, @ev_issues || issues, planned_hours)
      # AC
      @ac = CalculateAc.new(@basis_date, costs)
      # PV Actual
      @pv_actual = CalculatePv.new(@basis_date, issues, @region, @exclude_holiday)
      # PV Baseline or PV actual
      @pv_baseline = CalculatePv.new(@basis_date, baselines, @region, @exclude_holiday) unless baselines.nil?
      @pv = @pv_baseline || @pv_actual
    end
  end
end
