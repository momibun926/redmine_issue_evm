# The variance of the actual plan from the baseline, in numbers for the screen: how much BAC, the
# due date and the schedule of the project have moved.
module EvmBaselineVariance
  # The due date is counted in working days (when asked for), see EvmWorkingDays.
  include EvmWorkingDays
  # The hours of the days are compared without the error of their sums.
  include EvmHoursPrecision

  # Amounts of the variance of the baseline and the actual plan: how much
  # BAC and the due date of the project have moved.
  #
  # @param [CalculateEvmLogic::CalculateEvm] project_evm evm object of project
  # @param [Numeric] working_hours basis hours of a day
  # @param [Boolean] exclude_holiday count the due date difference in working days?
  # @param [String] region region of the holidays
  # @return [Hash] bac_hours (actual - baseline, in hours), bac_days (in days,
  #   nil without the basis hours), bac_changed, due_date_days (days the due
  #   date moved: positive is later; 0 when it moved only over non-working
  #   days), due_date_changed (the dates differ), schedule_changed (the daily
  #   PV differs) and changed (any of them). Empty without a baseline.
  def baseline_variance_amounts(project_evm, working_hours, exclude_holiday, region)
    actual = project_evm.pv_actual
    baseline = project_evm.pv_baseline
    return {} if baseline.blank?

    due_date = due_date_variance_amounts(actual.due_date, baseline.due_date, exclude_holiday, region)
    amounts = bac_variance_amounts(actual.bac, baseline.bac, working_hours).merge(due_date)
    amounts[:schedule_changed] = schedule_changed?(actual, baseline)
    amounts.merge(changed: amounts.values_at(:bac_changed, :due_date_changed, :schedule_changed).any?)
  end

  # Whether the PV of a day differs. The PV of a day is a sum over the issues, whose error depends
  # on the order they are added in: a difference of the error only is not a change.
  #
  # @param [CalculatePv] actual PV of the actual plan
  # @param [CalculatePv] baseline PV of the baseline
  # @return [Boolean] true when they have different days or hours
  def schedule_changed?(actual, baseline)
    return true if actual.daily.size != baseline.daily.size

    actual.daily.any? do |date, hours|
      !baseline.daily.key?(date) || !no_hours?(hours - baseline.daily[date])
    end
  end

  # Amount of the due date variance.
  #
  # @param [Date] actual_date due date of the actual plan
  # @param [Date] baseline_date due date of the baseline
  # @param [Boolean] exclude_holiday count in working days?
  # @param [String] region region of the holidays
  # @return [Hash] due_date_days and due_date_changed
  def due_date_variance_amounts(actual_date, baseline_date, exclude_holiday, region)
    { due_date_days: due_date_variance_days(actual_date, baseline_date, exclude_holiday, region),
      due_date_changed: actual_date != baseline_date }
  end

  # Amount of the BAC variance.
  #
  # @param [Numeric] actual_bac BAC of the actual plan
  # @param [Numeric] baseline_bac BAC of the baseline
  # @param [Numeric] working_hours basis hours of a day
  # @return [Hash] bac_hours, bac_days (nil without the basis hours) and
  #   bac_changed (they differ, by more than the error of the sums)
  def bac_variance_amounts(actual_bac, baseline_bac, working_hours)
    difference = actual_bac.to_f - baseline_bac.to_f
    days = working_hours.to_f.positive? ? shown_hours(difference, working_hours.to_f) : nil
    { bac_hours: comparable_hours(difference).round(2) + 0.0, bac_days: days, bac_changed: !no_hours?(difference) }
  end

  # Days the due date moved from the baseline: the days after the earlier
  # date up to the later one. When exclude_holiday is on, only the working
  # days are counted (a move from Friday to Sunday is 0 days).
  #
  # @param [Date] actual_date due date of the actual plan
  # @param [Date] baseline_date due date of the baseline
  # @param [Boolean] exclude_holiday leave out the non-working days and holidays?
  # @param [String] region region of the holidays
  # @return [Integer] positive when the actual due date is later
  def due_date_variance_days(actual_date, baseline_date, exclude_holiday, region)
    return 0 if actual_date.nil? || baseline_date.nil?

    earlier, later = [actual_date, baseline_date].minmax
    days = ((earlier + 1)..later).count { |date| variance_day?(date, exclude_holiday, region) }
    actual_date > baseline_date ? days : -days
  end

  # Whether a day is counted in the due date difference.
  #
  # @param [Date] date date
  # @param [Boolean] exclude_holiday leave out the non-working days and holidays?
  # @param [String] region region of the holidays
  # @return [Boolean] true if it is counted
  def variance_day?(date, exclude_holiday, region)
    !exclude_holiday || !(evm_non_working_day?(date) || public_holiday?(date, region))
  end
end
