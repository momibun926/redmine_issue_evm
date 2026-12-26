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
      div_value = etc_div_value(hours)
      return if [today_cpi(hours), div_value].any? { |value| value.nil? || value.zero? }

      etc = (bac(hours) - today_ev(hours)) / div_value
      etc.round(1)
    end

    # Estimate at Completion
    # Estimate at Completion (EAC) is the estimated cost of the project
    # at the end of the project.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric, nil] AC + ETC. nil without ETC.
    def eac(hours = 1)
      etc = etc(hours)
      (today_ac(hours) + etc).round(1) if etc
    end

    # Time estimate at completion (TEAC).
    # The estimated duration (working days) of the project, from earned schedule.
    #
    # @return [Numeric] SAC / TPI (whole days). 0 when TPI is 0 or cannot be calculated.
    def teac
      tpi = today_tpi
      teac = tpi.nil? || tpi.zero? ? 0 : @pv.sac / tpi
      teac.round(0)
    end

    # Variance at Completion
    # Variance at completion (VAC) is the variance
    # on the total budget at the end of the project.
    #
    # @param [Numeric] hours hours per day
    # @return [Numeric, nil] BAC - EAC. nil without EAC.
    def vac(hours = 1)
      eac = eac(hours)
      (bac(hours) - eac).round(1) if eac
    end

    # Time Variance at Completion (TVAC)
    # Indication of the estimated amount of time
    # that the project will be completed ahead or behind schedule.
    #
    # @return [Numeric] SAC - TEAC
    def tvac
      tvac = @pv.sac - teac
      tvac.round(1)
    end

    # Delay of the forecast finish date from the planned due date.
    #
    # @return [Integer, nil] days (calendar days; negative when ahead). nil without a forecast finish date
    def delay
      finish_date = forecast_finish_date
      finish_date && (finish_date - @pv.due_date).to_i
    end

    # End of project day.(forecast)
    #
    # @return [Date, nil] End of project date. nil when there is no pace to
    #   forecast it from: work has been done, but SPI is 0 (to 2 decimals)
    #   or cannot be calculated
    def forecast_finish_date
      # already finished project
      return @ev.max_date if format("%.1f", complete_ev) == "100.0"

      # not worked yet
      return @pv.due_date if today_ev.zero?

      # before schedule date
      return @basis_date if @basis_date < @pv.start_date

      # no pace: the rest days cannot be divided by SPI
      return if today_spi.to_f.zero?

      @pv.due_date < @basis_date ? overdue_forecast_finish_date : in_progress_forecast_finish_date
    end

    # Rest days: the remaining work (PV - EV) at the pace of SPI, in days.
    #
    # @param [Numeric] pv_value pv
    # @param [Numeric] ev_value ev
    # @param [Numeric] spi_value spi
    # @param [Numeric] basis_hours hours per day (plugin setting)
    # @return [Integer] rest days
    def rest_days(pv_value, ev_value, spi_value, basis_hours)
      ((pv_value - ev_value) / spi_value / basis_hours).round(0)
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

    # forecast finish date, when the basis date is after the planned due date.
    # The rest days are working days: with the holidays left out by the
    # setting, they are counted over the working days only.
    #
    # @return [Date] basis date + rest days
    def overdue_forecast_finish_date
      days = rest_days(@pv.cumulative[@pv.due_date], @ev.cumulative.values.max, today_spi, @working_hours)
      shift_working_days(@basis_date, days, @exclude_holiday, @region)
    end

    # forecast finish date, when the basis date is on or before the planned due date.
    # The rest days are working days, as above.
    #
    # @return [Date] due date + rest days
    def in_progress_forecast_finish_date
      days = rest_days(today_pv, today_ev, today_spi, @working_hours)
      shift_working_days(@pv.due_date, days, @exclude_holiday, @region)
    end
  end
end
