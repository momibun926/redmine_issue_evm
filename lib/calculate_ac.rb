# Calculation AC class.
# AC is the spent time of the issues of the calculation.
#
class CalculateAc < BaseCalculateEvm
  # min date of spent time (exclude basis date)
  attr_reader :min_date
  # max date of spent time (exclude basis date)
  attr_reader :max_date

  # Constructor
  #
  # @param [Date] basis_date basis date.
  # @param [Hash{Date => Numeric}] costs spent hours of each date (spent_on => hours)
  def initialize(basis_date, costs)
    super(basis_date)
    # daily AC
    # The "spent_on" is usually of type DATE. However, it is converted to DATE type
    # because the value may be selected by DATETIME type with TIMEZONE. #228
    @daily = costs.to_h { |spent_on, cost| [spent_on.to_date, cost] }
    # minimum first date
    # if no data, set basis date
    @min_date = @daily.keys.min || @basis_date
    # maximum last date
    # if no data, set basis date
    @max_date = @daily.keys.max || @basis_date
    # basis date
    @daily[@basis_date] ||= 0.0
    # cumulative AC
    @cumulative = create_cumulative_evm(@daily)
    @cumulative.reject! { |k, _v| @basis_date < k }
  end

  # Today's Actual cost
  #
  # @return [Numeric] AC on basis date
  def today_value
    @cumulative[@basis_date]
  end
end
