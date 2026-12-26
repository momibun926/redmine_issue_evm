# Chart data maker
# This module is a function of create data to display chart.
# Requires CalculateEvm class.
#
# Called as ChartDataMaker.evm_chart_data(...) /
# ChartDataMaker.performance_chart_data(...). Every method is a pure function
# of its arguments (a CalculateEvm, or plain values): no DB access and no
# Redmine/Rails helpers. `module_function` lets the methods call each other
# by bare name.
module ChartDataMaker
  # The helpers of the chart range and of the performance chart live in their
  # own files (lib/chart_data_maker/). They are extended (ChartDataMaker.foo)
  # and included, so they are reachable by their bare name from the methods
  # below either way. When ChartDataMaker is mixed in, these helpers are public
  # instance methods there (the methods below stay private, see above).
  include ChartRange
  include PerformanceSeries
  extend ChartRange
  extend PerformanceSeries

  module_function

  # Series of the EVM chart, in the order they are returned.
  PLOT_DATA_KIND = %i[labels pv_actual pv_daily pv_baseline ac ev bac eac eac_daily ac_forecast ev_forecast].freeze
  # Series drawn from the daily EVM values
  PLOT_DATA_KIND_EVM = %i[pv_actual pv_daily ac ev eac_daily].freeze
  # Series drawn only when the forecast option is on
  PLOT_DATA_KIND_FORECAST = %i[bac eac ac_forecast ev_forecast].freeze
  # The upper limit of the vertical axis of the EVM chart, to the largest value of the lines other than the daily EAC
  EAC_DAILY_AXIS_RATIO = 1.5

  # Create data for display chart for chartjs.
  #
  # 1. basis EVM data for chart
  # 2. When the forecast option is on, add the following data
  # * BAC top line
  # * EAC top line
  # * forecast AC (forecast finish date)
  # * forecast EV (forecast finish date)
  #
  # @param [CalculateEvmLogic::CalculateEvm] evm evm calculation object
  # @return [Hash{Symbol => Array}] labels and the values of each series, one for each label
  def evm_chart_data(evm)
    plot_data = Hash.new { |h, k| h[k] = [] }
    # start date and end date of chart
    duration = chart_duration(evm)
    add_evm_plot_data(plot_data, evm, duration)
    add_forecast_plot_data(plot_data, evm, duration) if evm.forecast
    PLOT_DATA_KIND.index_with { |kind| plot_data[kind] }
  end

  # The estimated hours of each day of the EVM chart, of the issues now (not of the baseline).
  #
  # @param [CalculateEvmLogic::CalculateEvm] evm evm calculation object
  # @return [Array<Float, nil>] hours, one for each label of the chart
  def pv_actual_daily_data(evm)
    chart_dates(evm).map { |date| evm_round(evm.pv_actual.daily[date]) }
  end

  # Add the EVM chart series (PV, AC, EV, ...) of each date in the chart duration.
  #
  # @param [Hash] plot_data series of chart, kind => values of each date
  # @param [CalculateEvmLogic::CalculateEvm] evm evm calculation object
  # @param [Hash] duration start date and end date for chart
  def add_evm_plot_data(plot_data, evm, duration)
    evm_data_source = create_evm_chart_data_source(evm)
    (duration[:start_date]..duration[:end_date]).each do |chart_date|
      plot_data[:labels] << chart_label(chart_date)
      plot_data[:pv_baseline] << evm_round(evm_data_source[:pv_baseline][chart_date]) if evm.pv_baseline.present?
      add_evm_plot_values(plot_data, evm_data_source, chart_date)
    end
  end

  # Add the values of PV, EV, AC, ... on a date to the EVM chart series.
  #
  # @param [Hash] plot_data series of chart, kind => values of each date
  # @param [Hash] evm_data_source evm data for chart, kind => values of each date
  # @param [Date] chart_date date on the chart
  def add_evm_plot_values(plot_data, evm_data_source, chart_date)
    PLOT_DATA_KIND_EVM.each do |kind|
      plot_data[kind] << evm_round(evm_data_source[kind][chart_date])
    end
  end

  # Add the forecast series (BAC, EAC top line, forecast AC and EV) of each date in the chart duration.
  #
  # @param [Hash] plot_data series of chart, kind => values of each date
  # @param [CalculateEvmLogic::CalculateEvm] evm evm calculation object
  # @param [Hash] duration start date and end date for chart
  def add_forecast_plot_data(plot_data, evm, duration)
    forecast_data_source = create_forecast_chart_data_source(evm, duration)
    (duration[:start_date]..duration[:end_date]).each do |chart_date|
      PLOT_DATA_KIND_FORECAST.each do |kind|
        plot_data[kind] << evm_round(forecast_data_source[kind][chart_date])
      end
    end
  end

  # Create data for display performance chart.
  #
  # @param [CalculateEvmLogic::CalculateEvm] evm evm calculation object
  # @return [Hash{Symbol => Array}] labels, and spi, cpi and cr of each label
  def performance_chart_data(evm)
    source = performance_chart_source(evm)
    dates = performance_chart_dates(evm)
    { labels: dates.map { |date| chart_label(date) } }.merge(performance_chart_series(dates, *source))
  end

  # The upper limit of the vertical axis of the EVM chart, when the daily EAC goes over it.
  #
  # The daily EAC (AC + (BAC - EV) / CPI) is very large on the first days, when EV and AC are small and CPI is
  # near 0, and it stretches the axis so that the other lines are squeezed at the bottom. The limit is
  # EAC_DAILY_AXIS_RATIO times the largest value of the other series (BAC, EAC, PV, EV, AC, ...), rounded up to
  # two significant digits. The part of the daily EAC above it is cut by the chart.
  #
  # @param [Hash{Symbol => Array}] chart_data the series of the EVM chart (see #evm_chart_data)
  # @return [Numeric, nil] the limit, nil when the daily EAC does not go over it (the axis is automatic)
  def eac_daily_axis_max(chart_data)
    base = chart_data.except(:labels, :eac_daily).values.flatten.compact.max
    daily = chart_data[:eac_daily].to_a.compact.max
    return nil if base.nil? || daily.nil? || base <= 0

    limit = base * EAC_DAILY_AXIS_RATIO
    daily > limit ? round_up_two_digits(limit) : nil
  end

  # Round a positive number up to two significant digits (28960 -> 29000).
  #
  # @param [Numeric] value positive number
  # @return [Numeric] rounded up value
  def round_up_two_digits(value)
    unit = 10.0**(Math.log10(value).floor - 1)
    ((value / unit).ceil * unit).round(6)
  end

  # create forecast data
  #
  # @param [CalculateEvmLogic::CalculateEvm] evm evm object
  # @param [Hash] chart_duration start date and end date for chart
  # @return [Hash{Symbol => Hash}] bac, eac, ac_forecast and ev_forecast: the two ends (date => value) of each line
  def create_forecast_chart_data_source(evm, chart_duration)
    start_date = chart_duration[:start_date]
    end_date = chart_duration[:end_date]
    finish_date = evm.forecast_finish_date
    {
      # top line of BAC
      bac: { start_date => evm.bac, end_date => evm.bac },
      # top line of EAC
      eac: { start_date => evm.eac, end_date => evm.eac },
      # forecast line of AC
      ac_forecast: forecast_line(evm, evm.today_ac, finish_date, evm.eac),
      # forecast line of EV
      ev_forecast: forecast_line(evm, evm.today_ev, finish_date, evm.bac)
    }
  end

  # The two ends of a forecast line, from the basis date to the forecast finish date.
  #
  # @param [CalculateEvmLogic::CalculateEvm] evm evm object
  # @param [Numeric] today_value value on the basis date
  # @param [Date, nil] finish_date forecast finish date
  # @param [Numeric, nil] finish_value value on the forecast finish date
  # @return [Hash{Date => Numeric}] date => value, empty (no line) without a forecast finish date or a value on it
  def forecast_line(evm, today_value, finish_date, finish_value)
    return {} if finish_date.nil? || finish_value.nil?

    { evm.basis_date => today_value, finish_date => finish_value }
  end

  # create evm chart data source
  #
  # @param [CalculateEvmLogic::CalculateEvm] evm evm object
  # @return [Hash{Symbol => Hash}] pv_actual, pv_baseline, pv_daily, ev, ac and eac_daily: date => value
  def create_evm_chart_data_source(evm)
    adjust_date = chart_adjust_date(evm)
    ev_hash = evm.ev.cumulative_at(adjust_date)
    ac_hash = evm.ac.cumulative_at(adjust_date)
    pv_chart_data_source(evm).merge(pv_daily: evm.pv.daily,
                                    ev: ev_hash,
                                    ac: ac_hash,
                                    eac_daily: calculate_eac_daily(evm.bac, ev_hash, ac_hash))
  end

  # PV data of actual (and baseline) for chart. Always within due date.
  #
  # @param [CalculateEvmLogic::CalculateEvm] evm evm object
  # @return [Hash] pv_actual, and pv_baseline when baseline is selected
  def pv_chart_data_source(evm)
    data_source = { pv_actual: evm.pv_actual.cumulative_at(evm.pv_actual.due_date) }
    data_source[:pv_baseline] = evm.pv_baseline.cumulative_at(evm.pv_baseline.due_date) if evm.pv_baseline.present?
    data_source
  end

  # calculate daily EAC: AC + (BAC - EV) / CPI of each date of EV.
  #
  # @param [Numeric] bac BAC
  # @param [Hash] ev_hash EV adjusted for chart
  # @param [Hash] ac_hash AC adjusted for chart
  # @return [Hash{Date => Float}] EAC daily. No value on a date on which CPI cannot be
  #   calculated (AC is 0) or is 0, as EAC of the basis date
  def calculate_eac_daily(bac, ev_hash, ac_hash)
    temp_hash = {}
    ev_hash.each do |ev_date, ev_value|
      ac_value = ac_hash.select { |ac_date, _value| ac_date <= ev_date }.values.max
      # EV / AC: calculate_spi only divides its first value by the second
      cpi_value = finite_value(calculate_spi(ev_value, ac_value))
      next if cpi_value.nil? || cpi_value.zero?

      temp_hash[ev_date] = ac_value + ((bac - ev_value) / cpi_value)
    end
    temp_hash
  end
end
