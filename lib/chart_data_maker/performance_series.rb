module ChartDataMaker
  # Series of the performance chart (SPI, CPI, CR), the interpolation of the values between dates and the rounding.
  # Extended into ChartDataMaker.
  module PerformanceSeries
    # SPI, CPI and CR of each date for performance chart.
    #
    # @param [Array<Date>] dates all dates on the chart
    # @param [Hash] new_ev EV of all dates
    # @param [Hash] new_ac AC of all dates
    # @param [Hash] new_pv PV of all dates
    # @return [Hash{Symbol => Array}] spi, cpi and cr of each date (nil when it cannot be calculated)
    def performance_chart_series(dates, new_ev, new_ac, new_pv)
      {
        spi: dates.map { |date| finite_value(calculate_spi(new_ev[date], new_pv[date])) },
        cpi: dates.map { |date| finite_value(calculate_cpi(new_ev[date], new_ac[date])) },
        cr: dates.map { |date| finite_value(calculate_cr(new_ev[date], new_ac[date], new_pv[date])) }
      }
    end

    # A ratio, or nil when its divisor was 0 (Infinity or NaN).
    #
    # @param [Float, nil] value ratio
    # @return [Float, nil] value
    def finite_value(value)
      value if value&.finite?
    end

    # EV, AC and PV of all dates for performance chart.
    #
    # @param [CalculateEvmLogic::CalculateEvm] evm evm calculation object
    # @return [Array] EV, AC and PV hash. Key:Date, Value:cumulative value of each days
    def performance_chart_source(evm)
      adjust_date = chart_adjust_date(evm)
      start_date = evm.chart_start_date
      [evm.ev.cumulative_at(adjust_date), evm.ac.cumulative_at(adjust_date), evm.pv.cumulative].map do |values|
        # nothing is made for the days before the chart: the EV of an old creation
        # date is in the value of the start date (BaseCalculateEvm#show_from)
        complement_evm_value(values.select { |date, _value| date >= start_date })
      end
    end

    # EVM value of each date, for performance chart: the days without a value
    # between two dates are filled on a straight line.
    #
    # @param [Hash{Date => Numeric}] evm_hash cumulative EVM values, ascending date
    # @return [Hash{Date => Numeric}] EVM value of every date from the first to the last
    def complement_evm_value(evm_hash)
      before_date = evm_hash.keys.min
      before_value = evm_hash[before_date]
      evm_hash.each_with_object({}) do |(date, value), temp|
        dif_days = (date - before_date - 1).to_i
        # one step more than the days between, so that the value is reached on its own date
        step = (value - before_value).fdiv(dif_days + 1)
        temp.merge!(interpolate_evm_value(before_date, before_value, dif_days, step))
        before_date = date
        before_value = value
        temp[date] = value
      end
    end

    # The cumulative value of each date: that of the last date on or before it.
    #
    # @param [Hash{Date => Numeric}] cumulative cumulative values, ascending date
    # @param [Array<Date>] dates dates, ascending
    # @return [Hash{Date => Numeric}] date => value (nil before the first value)
    def values_until(cumulative, dates)
      rows = cumulative.to_a
      value = nil
      dates.index_with do |date|
        value = rows.shift.last while rows.any? && rows.first.first <= date
        value
      end
    end

    # EVM value of the days between two dates, on a straight line.
    #
    # @param [Date] before_date previous date which has the value
    # @param [Numeric] before_value value of the previous date
    # @param [Numeric] dif_days days between the dates (exclude both)
    # @param [Numeric] dif_value difference of value per a day
    # @return [Hash] EVM value of the days between. empty when there is no day between.
    def interpolate_evm_value(before_date, before_value, dif_days, dif_value)
      sum_value = 0.0
      (1..dif_days).each_with_object({}) do |add_days, filled|
        sum_value += dif_value
        filled[before_date + add_days] = before_value + sum_value
      end
    end

    # round function for evm value
    #
    # @param [Numeric, nil] evm_value EVM value
    # @return [Numeric, nil] rounded EVM value (to two decimals) or nil
    def evm_round(evm_value)
      evm_value.presence&.round(2)
    end

    # calculate spi
    #
    # @param [Numeric] ev_value EV value at the day
    # @param [Numeric] pv_value PV value at the day
    # @return [Float, nil] SPI (EV / PV), nil when a value is missing
    def calculate_spi(ev_value, pv_value)
      if ev_value.nil? || pv_value.nil?
        nil
      else
        evm_round(ev_value / pv_value)
      end
    end

    # calculate cpi
    #
    # @param [Numeric] ev_value EV value at the day
    # @param [Numeric] ac_value AC value at the day
    # @return [Float, nil] CPI (EV / AC), nil when a value is missing
    def calculate_cpi(ev_value, ac_value)
      if ev_value.nil? || ac_value.nil?
        nil
      else
        evm_round(ev_value / ac_value)
      end
    end

    # calculate cr
    #
    # @param [Numeric] ev_value EV value at the day
    # @param [Numeric] ac_value AC value at the day
    # @param [Numeric] pv_value PV value at the day
    # @return [Float, nil] CR (SPI * CPI), nil when a value is missing
    def calculate_cr(ev_value, ac_value, pv_value)
      if ev_value.nil? || ac_value.nil? || pv_value.nil?
        nil
      else
        evm_round((ev_value / pv_value) * (ev_value / ac_value))
      end
    end
  end
end
