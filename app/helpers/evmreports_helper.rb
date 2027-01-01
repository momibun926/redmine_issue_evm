# reports helper: the helpers of the report pages.
module EvmreportsHelper
  include CommonHelper
  include EvmWorkingDays

  # Get baseline name
  #
  # @param [Evmbaseline, nil] baseline baseline object
  # @return [String] baseline subject, "" without a baseline
  def baseline_name(baseline)
    baseline.present? ? baseline.subject : ""
  end

  # EVM(Status date) Difference: the working days from the previous status date
  # to the status date (both included).
  #
  # @param [Date, String, nil] status_date report date (nil: it was not a date)
  # @param [Date, String, nil] prev_status_date previously reported date
  # @param [Boolean] exclude_holiday leave out the non-working days and holidays?
  # @param [String] region region of the holidays
  # @return [Integer, nil] number of working days, nil without a previous report or a status date,
  #   and with a date out of BaseevmController::BASIS_DATE_RANGE (a report saved before it was checked)
  def evm_report_status_date_difference(status_date, prev_status_date, exclude_holiday, region)
    dates = [prev_status_date, status_date].compact.map(&:to_date)
    return unless dates.size == 2 && dates.all? { |date| BaseevmController::BASIS_DATE_RANGE.cover?(date) }

    working_days(dates.first, dates.last, exclude_holiday, region).size
  end

  # The unit of the EVM values of a report.
  #
  # @param [ProjectEvmreport] report report
  # @return [String] "Hours" or "Days"
  def evm_report_unit(report)
    l(report.evm_unit == "day" ? :label_display_unit_day : :label_display_unit_hour)
  end

  # EVM Difference
  #
  # @param [Numeric, nil] report_value reported value
  # @param [Numeric, nil] prev_report_value previously reported value
  # @return [Float, String] Difference (to 0.1), "" without one of the values
  def evm_report_difference(report_value, prev_report_value)
    return "" if report_value.nil? || prev_report_value.nil?

    (report_value - prev_report_value).to_f.round(1)
  end
end
