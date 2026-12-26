require File.expand_path("../../test_helper", __dir__)

# EvmCardHelper#evm_judged_cell (through CommonHelper): a cell of the tables of
# the EVM values in the colors of its judgement, as the badges of the cards.
class CommonHelperTest < ActionView::TestCase
  include CommonHelper

  CFG_PARAM = { limit_spi: 0.9, caution_spi: 1.0, limit_sv: -16.0, caution_sv: 0.0 }.freeze

  # EVM values in hours, divided by the hours given (as CalculateEvm)
  class FakeEvm
    def initialize(values)
      @values = values
    end

    %i[pv sv spi].each do |name|
      define_method(:"today_#{name}") { |hours = 1| (@values.fetch(name) / (name == :spi ? 1 : hours)).round(2) }
    end
  end

  def test_a_ratio_at_or_below_the_limit_is_late
    assert_match(/class="evm-cell-late"/, evm_judged_cell(:spi, evm(spi: 0.9), CFG_PARAM))
  end

  def test_a_ratio_below_the_caution_value_is_caution
    assert_match(/class="evm-cell-caution"/, evm_judged_cell(:spi, evm(spi: 0.95), CFG_PARAM))
  end

  def test_a_ratio_at_or_above_the_caution_value_is_good
    assert_match(/class="evm-cell-good"/, evm_judged_cell(:spi, evm(spi: 1.0), CFG_PARAM))
  end

  def test_a_variance_is_judged_in_hours_and_shown_in_the_unit_of_the_table
    assert_match(%r{<td class="evm-cell-late">-2.0</td>}, evm_judged_cell(:sv, evm(sv: -16.0), CFG_PARAM, hours: 8))
  end

  def test_a_ratio_has_two_decimals_on_the_breakdown_pages
    assert_equal '<td class="evm-cell-late">0.80</td>', evm_breakdown_cell(:spi, evm(spi: 0.8), CFG_PARAM, 1)
    assert_equal '<td class="evm-cell-late">0.8</td>', evm_judged_cell(:spi, evm(spi: 0.8), CFG_PARAM)
    assert_equal '<td class="evm-cell-good">4.0</td>', evm_breakdown_cell(:sv, evm(sv: 4.0), CFG_PARAM, 1)
  end

  def test_a_cell_with_an_id
    assert_match(/id="SV_HOURS"/, evm_judged_cell(:sv, evm(sv: 4.0), CFG_PARAM, id: "SV_HOURS"))
  end

  def test_nothing_is_judged_before_anything_is_planned
    assert_equal "<td>0.0</td>", evm_judged_cell(:spi, evm(pv: 0.0, spi: 0.0), CFG_PARAM)
  end

  private

  def evm(values)
    FakeEvm.new({ pv: 10.0, sv: 0.0, spi: 1.0 }.merge(values))
  end
end
