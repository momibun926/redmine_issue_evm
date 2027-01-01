# Calculation EVM base class.
# This class is base class of calculate AC, EV, PV(issues, baseline)
#
class BaseCalculateEvm
  # Basis date
  attr_reader :basis_date
  # daily element
  attr_reader :daily
  # cumulative by date
  attr_reader :cumulative

  # Constructor
  #
  # @param [Date] basis_date basis date.
  def initialize(basis_date)
    # basis date
    @basis_date = basis_date
  end

  # The value of today: PV, EV or AC on the basis date.
  #
  # @return [Numeric] cumulative value on the basis date
  def today_value
    @cumulative[@basis_date]
  end

  # Cumulative values up to the target date.
  #
  # @param [Date] target_date last date to include
  # @return [Hash{Date => Numeric}] cumulative values of the dates on or before the target date
  def cumulative_at(target_date)
    @cumulative.select { |k, _v| k <= target_date }
  end

  # Give a date its cumulative value, when there is a value before it, so that the
  # total is shown on a chart or a CSV that starts after that value.
  #
  # @param [Date] date the first date shown
  def show_from(date)
    return if date > @basis_date || @cumulative.key?(date)

    before = @cumulative.keys.select { |day| day < date }.max
    return if before.nil?

    @cumulative = @cumulative.merge(date => @cumulative[before]).sort.to_h
  end

  private

  # Accumulate the daily values in ascending order of date.
  #
  # @param [Hash{Date => Numeric}] evm_hash daily values
  # @return [Hash{Date => Float}] cumulative values. Key:date, Value:sum of the values up to the date
  def create_cumulative_evm(evm_hash)
    temp_hash = {}
    sum_value = 0.0
    evm_hash.sort_by { |key, _val| key }.each do |date, value|
      sum_value += value
      temp_hash[date] = sum_value
    end
    temp_hash
  end

  # Add a value to the value of a day.
  #
  # @param [Numeric, nil] evm_value current value of the day (nil when the day has none yet)
  # @param [Numeric] value value to add
  # @param [Numeric] done_ratio percentage of the value to add (100 adds all of it)
  # @return [Float] value of the day after the addition
  def add_daily_evm_value(evm_value, value, done_ratio = 100)
    add_value = value.to_f * done_ratio.fdiv(100)
    evm_value.nil? ? add_value : evm_value.to_f + add_value
  end
end
