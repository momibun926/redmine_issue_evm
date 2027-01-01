module CalculateEvmLogic
  # Schedule and cost performance indicators (SPI, CPI, CR, TPI, TCPI) and the earned schedule values (ES, AT, TV).
  # Mixed into CalculateEvmLogic::CalculateEvm, whose instance variables the methods use.
  #
  # The ratios are calculated from PV, EV and AC as they are, not from the values
  # rounded to 0.1 for display, so they are the same in hours and in days and as
  # on the performance chart. +hours+ does not change them.
  module PerformanceIndicators
    # Earned schedule (ES)
    #
    # @return [Numeric, nil] days (to 0.1 day). nil when BAC is 0 (there is no plan to measure against).
    def today_es
      @pv.today_es(@ev.today_value).round(1) unless no_hours?(@pv.bac)
    end

    # Actual time (AT)
    # Working days from the planned start date to the basis date (or the finished date).
    #
    # @return [Integer] days
    def today_at
      @pv.today_at(@finished_date || @basis_date)
    end

    # Time variance (TV)
    # How much ahead or behind the schedule a project is running on time base.
    #
    # @return [Numeric, nil] days (to 0.1 day). nil without ES.
    def today_tv
      es = today_es
      (es - today_at).round(1) if es
    end

    # Schedule Performance Indicator
    # Schedule Performance Indicator (SPI) is an index showing
    # the efficiency of the time utilized on the project.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric, nil] EV / PV on basis date. nil when PV is 0.
    def today_spi(_hours = 1)
      ratio_of(@ev.today_value, @pv.today_value)
    end

    # Time Performance Indicator
    # TPI is greater than 1, then the project is ahead of schedule and
    # if it is less than 1, then the project is behind schedule.
    #
    # @return [Numeric, nil] earned schedule (days) / Actual time (days), from ES before it is
    #   rounded to 0.1 day. 0 when ES is 0.
    #   nil without ES, and when AT is 0 (the status date, or the finished date, is before
    #   the planned start date).
    def today_tpi
      return if no_hours?(@pv.bac) || today_at.zero?

      es = @pv.today_es(@ev.today_value)
      return 0 if no_hours?(es)

      comparable_hours(es.fdiv(today_at)).round(2)
    end

    # Cost Performance Indicator
    # Cost Performance Indicator (CPI) is an index showing
    # the efficiency of the utilization of the resources on the project.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric, nil] EV / AC on basis date. nil when AC is 0.
    def today_cpi(_hours = 1)
      ratio_of(@ev.today_value, @ac.today_value)
    end

    # Critical ratio
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric, nil] SPI * CPI. nil when one of them cannot be calculated.
    def today_cr(hours = 1)
      return unless today_spi(hours) && today_cpi(hours)

      ((@ev.today_value / @pv.today_value) * (@ev.today_value / @ac.today_value)).round(2)
    end

    # To Complete Cost Performance Indicator
    # To Complete Cost Performance Indicator (TCPI) is an index showing
    # the efficiency at which the resources on the project should be utilized
    # for the remainder of the project.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric, nil] (BAC - EV) / (BAC - AC), to two decimals. nil when BAC is 0,
    #   AC has reached BAC (no budget is left for the rest of the work) or EV is over BAC
    #   (no work is left to measure).
    def tcpi(_hours = 1)
      return if no_hours?(@pv.bac)

      remaining_budget = @pv.bac - @ac.today_value
      return unless comparable_hours(remaining_budget).positive?

      remaining_work = @pv.bac - @ev.today_value
      return if comparable_hours(remaining_work).negative?

      (remaining_work / remaining_budget).round(2)
    end

    private

    # A ratio to two decimals.
    #
    # @param [Numeric] value dividend
    # @param [Numeric] divisor divisor
    # @return [Numeric, nil] value / divisor. nil when the divisor is 0.
    def ratio_of(value, divisor)
      (value / divisor).round(2) unless no_hours?(divisor)
    end
  end
end
