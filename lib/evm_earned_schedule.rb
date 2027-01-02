# Earned schedule (ES) of the plan, for CalculatePv: the working days from
# the start of the plan to the point at which the PV equals EV, with the
# part of a day interpolated (the standard way of the earned schedule).
# It uses the instance variables of CalculatePv (@state, @cumulative,
# @start_date, @first_day, @basis_date) and its #amount_working_days.
module EvmEarnedSchedule
  include EvmHoursPrecision

  # Earned schedule (ES)
  # This duration from the beginning of the project to the date
  # on which the PV should have been equal to the current value of EV.
  # The whole working days before the day on which the PV goes above EV, and
  # the part of that day that EV has earned:
  # C + (EV - PV_C) / (PV_C+1 - PV_C).
  #
  # @param [Numeric] ev_value EV value of basis date.
  # @return [Numeric] earned schedule (working days, with a fraction). 0 before the plan starts.
  def today_es(ev_value)
    return 0 if @state == :before_plan

    pv = es_cumulative
    # without the errors of the sums: the days without a plan after the day on which
    # the PV reaches EV are earned too
    next_date = pv.keys.find { |date| comparable_hours(pv[date]) > comparable_hours(ev_value) }
    # EV has reached the whole plan
    return amount_working_days(@start_date, pv.keys.max) if next_date.nil?

    working_days_before(next_date) + earned_part_of_day(pv, next_date, ev_value)
  end

  private

  # The cumulative PV that ES is read from: after the due date, the plan
  # without the basis date.
  #
  # @return [Hash] Key:Date, Value:cumulative PV
  def es_cumulative
    @state == :overdue ? @cumulative.select { |date, _value| date < @basis_date } : @cumulative
  end

  # The part of a day of the plan that EV has earned: (EV - PV_C) / (PV_C+1 - PV_C).
  #
  # @param [Hash] cumulative cumulative PV
  # @param [Date] date the first day on which the PV goes above EV
  # @param [Numeric] ev_value EV value of basis date
  # @return [Numeric] from 0 up to 1
  def earned_part_of_day(cumulative, date, ev_value)
    before = cumulative.select { |day, _value| day < date }.values.max || 0.0
    (ev_value - before) / (cumulative[date] - before)
  end

  # Working days of the plan before a date.
  #
  # @param [Date] date date
  # @return [Integer] working days from the first day with PV to the day before the date
  def working_days_before(date)
    date > @first_day ? amount_working_days(@first_day, date - 1) : 0
  end
end
