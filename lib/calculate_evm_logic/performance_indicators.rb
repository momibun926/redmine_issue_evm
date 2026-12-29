module CalculateEvmLogic
  # Schedule and cost performance indicators (SPI, CPI, CR, TPI, TCPI) and the earned schedule values (ES, AT, TV).
  # Mixed into CalculateEvmLogic::CalculateEvm, whose instance variables the methods use.
  module PerformanceIndicators
    # Earned schedule (ES)
    #
    # @return [Numeric] days (to 0.1 day)
    def today_es
      @pv.today_es(today_ev).round(1)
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
    # @return [Numeric] days (to 0.1 day)
    def today_tv
      (today_es - today_at).round(1)
    end

    # Schedule Performance Indicator
    # Schedule Performance Indicator (SPI) is an index showing
    # the efficiency of the time utilized on the project.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric, nil] EV / PV on basis date. nil when PV is 0.
    def today_spi(hours = 1)
      pv = today_pv(hours)
      (today_ev(hours) / pv).round(2) unless pv.zero?
    end

    # Time Performance Indicator
    # TPI is greater than 1, then the project is ahead of schedule and
    # if it is less than 1, then the project is behind schedule.
    #
    # @return [Numeric, nil] earned schedule (days) / Actual time (days). 0 when ES is 0.
    #   nil when AT is 0 (finished before the planned start date).
    def today_tpi
      return 0 if today_es.zero?
      return if today_at.zero?

      today_es.fdiv(today_at).round(2)
    end

    # Cost Performance Indicator
    # Cost Performance Indicator (CPI) is an index showing
    # the efficiency of the utilization of the resources on the project.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric, nil] EV / AC on basis date. nil when AC is 0.
    def today_cpi(hours = 1)
      ac = today_ac(hours)
      (today_ev(hours) / ac).round(2) unless ac.zero?
    end

    # Critical ratio
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric, nil] SPI * CPI. nil when one of them cannot be calculated.
    def today_cr(hours = 1)
      spi = today_spi(hours)
      cpi = today_cpi(hours)
      (spi * cpi).round(2) if spi && cpi
    end

    # To Complete Cost Performance Indicator
    # To Complete Cost Performance Indicator (TCPI) is an index showing
    # the efficiency at which the resources on the project should be utilized
    # for the remainder of the project.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric, nil] (BAC - EV) / (BAC - AC). 0.0 when BAC is 0.
    #   nil when AC has reached BAC (no budget is left for the rest of the work).
    def tcpi(hours = 1)
      return 0.0 if bac(hours).zero?

      remaining_budget = bac(hours) - today_ac(hours)
      return unless remaining_budget.positive?

      ((bac(hours) - today_ev(hours)) / remaining_budget).round(1)
    end
  end
end
