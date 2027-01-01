module CalculateEvmLogic
  # Forecasts of the completion of the project: ETC, EAC, VAC, TEAC, TVAC and the forecast finish date.
  # Mixed into CalculateEvmLogic::CalculateEvm, whose instance variables the methods use.
  module CompletionForecast
    # Estimate to Complete
    # Estimate to Complete (ETC) is the estimated cost required
    # to complete the remainder of the project.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric, nil] (BAC - EV) / divisor of the ETC method (see #etc_div_value). nil when CPI
    #   is 0 or cannot be calculated, whatever the method (there is no cost to forecast from), and
    #   when the divisor is.
    def etc(hours = 1)
      value = remaining_cost
      shown_hours(value, hours) if value
    end

    # Estimate at Completion
    # Estimate at Completion (EAC) is the estimated cost of the project
    # at the end of the project.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric, nil] AC + ETC. nil without ETC.
    def eac(hours = 1)
      value = cost_at_completion
      shown_hours(value, hours) if value
    end

    # Time estimate at completion (TEAC).
    # The estimated duration (working days) of the project, from earned schedule.
    #
    # @return [Numeric, nil] SAC / TPI (whole days), from ES / AT before they are rounded.
    #   nil when TPI is 0 as it is shown (nothing earned yet) or cannot be calculated.
    def teac
      tpi = today_tpi
      return if tpi.nil? || tpi.zero?

      # SAC / (ES / AT)
      comparable_hours(@pv.sac * today_at / @pv.today_es(@ev.today_value).to_f).round(0)
    end

    # Variance at Completion
    # Variance at completion (VAC) is the variance
    # on the total budget at the end of the project.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric, nil] BAC - EAC. nil without EAC.
    def vac(hours = 1)
      value = cost_at_completion
      shown_hours(@pv.bac - value, hours) if value
    end

    # Time Variance at Completion (TVAC)
    # Indication of the estimated amount of time
    # that the project will be completed ahead or behind schedule.
    #
    # @return [Numeric, nil] SAC - TEAC. nil without TEAC.
    def tvac
      days = teac
      (@pv.sac - days).round(1) if days
    end

    # End of project day.(forecast)
    #
    # @return [Date, nil] the finished date, the planned due date without a pace yet, or the
    #   TEAC-th working day. nil when there is EV but no TEAC to count (TPI is 0 to 2 decimals),
    #   and when nothing is earned and the due date is past
    def forecast_finish_date
      # already finished project
      return @finished_date if @finished_date

      # not worked yet, or before the planned start date: there is no pace yet
      return due_date_ahead if no_hours?(@ev.today_value) || @basis_date < @pv.start_date

      # no pace: there is no TEAC to count
      days = teac
      return if days.nil? || days.zero?

      teac_finish_date(days)
    end

    # Divisor of ETC by the ETC method of the setting:
    # method1 is 1.0, method2 is CPI, method3 is CR (SPI * CPI). Others are CPI.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric, nil] divisor. nil when CPI or CR cannot be calculated.
    def etc_div_value(hours = 1)
      case @etc_method
      when "method1"
        1.0
      when "method2"
        today_cpi(hours)
      when "method3"
        today_cr(hours)
      else
        today_cpi(hours)
      end
    end

    private

    # @return [Date, nil] the planned due date, nil when it is before the basis date
    def due_date_ahead
      @pv.due_date unless @pv.due_date < @basis_date
    end

    # ETC in hours, not rounded. Whether there is one is judged by CPI and the
    # divisor as they are shown (two decimals); the calculation does not use the
    # rounded ratios.
    #
    # @return [Float, nil] hours
    def remaining_cost
      return if [today_cpi, etc_div_value].any? { |value| value.nil? || value.zero? }

      (@pv.bac - @ev.today_value) / unrounded_etc_divisor
    end

    # EAC in hours, not rounded.
    #
    # @return [Float, nil] hours
    def cost_at_completion
      value = remaining_cost
      @ac.today_value + value if value
    end

    # The divisor of ETC (see #etc_div_value) before it is rounded. Called only
    # when CPI (and with method3, CR) can be calculated.
    #
    # @return [Float] divisor
    def unrounded_etc_divisor
      return 1.0 if @etc_method == "method1"

      cpi = @ev.today_value.fdiv(@ac.today_value)
      @etc_method == "method3" ? cpi * @ev.today_value.fdiv(@pv.today_value) : cpi
    end

    # The last of TEAC working days from the planned start date, as the earned
    # schedule table counts the duration. Not before the basis date: work is
    # left, and TPI is rounded.
    #
    # @param [Numeric] days TEAC
    # @return [Date] forecast finish date
    def teac_finish_date(days)
      [shift_working_days(@pv.start_date - 1, days, @exclude_holiday, @region), @basis_date].max
    end
  end
end
