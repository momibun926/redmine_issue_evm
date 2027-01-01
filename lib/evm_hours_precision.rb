# Hours are sums of decimal fractions, which are not exact (0.1 + 0.2 is
# 0.30000000000000004): they are rounded to 6 decimals before they are compared,
# so that only this error is left out. A value calculated from others is rounded
# once, when it is given to be shown.
module EvmHoursPrecision
  DECIMALS = 6

  private

  # A calculated value in the unit of a table, rounded to be shown. The parts of
  # it are not rounded before.
  #
  # @param [Numeric] value hours
  # @param [Numeric] hours hours per unit (1, or the hours of a day)
  # @return [Float] value to one decimal (never -0.0)
  def shown_hours(value, hours)
    # adding 0.0 turns -0.0 into 0.0
    comparable_hours(value / hours).round(1) + 0.0
  end

  # Hours to compare with others.
  #
  # @param [Numeric] hours hours
  # @return [Numeric] hours to 6 decimals
  def comparable_hours(hours)
    hours.round(DECIMALS)
  end

  # Whether hours are 0.
  #
  # @param [Numeric] hours hours
  # @return [Boolean]
  def no_hours?(hours)
    comparable_hours(hours).zero?
  end
end
