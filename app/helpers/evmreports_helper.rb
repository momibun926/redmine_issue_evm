# reports helper
module EvmreportsHelper
  include CommonHelper
  include EvmWorkingDays

  # Get baseline name
  #
  # @param [object] baseline baseline object
  # @return [String] baseline subject
  def baseline_name(baseline)
    baseline.present? ? baseline.subject : ""
  end

  # EVM(Status date) Difference
  #
  # @param [String] status_date report date
  # @param [String] prev_status_date previously reported date
  # @param [Boolean] exclude_holiday leave out the non-working days and holidays?
  # @param [String] region region
  # @return [Array] working days
  def evm_report_status_date_difference(status_date, prev_status_date, exclude_holiday, region)
    return if prev_status_date.nil?

    working_days(prev_status_date.to_date, status_date.to_date, exclude_holiday, region).size
  end

  # EVM Difference
  #
  # @param [Numeric] report_value reported value
  # @param [Numeric] prev_report_value previously reported value
  # @return [Numeric] Difference
  def evm_report_difference(report_value, prev_report_value)
    prev_report_value.nil? ? "" : (report_value - prev_report_value).to_f.round(1)
  end
end
