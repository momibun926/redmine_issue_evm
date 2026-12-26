# The helpers of the breakdown pages (by version, assignee, parent issue and tracker).
module EvmBreakdownHelper
  # The indicators that are ratios (SV and CV are hours or days)
  RATIO_INDICATORS = %i[spi cpi cr].freeze

  # A cell of SV, CV, SPI, CPI or CR in the colors of its judgement, SPI, CPI and CR
  # always with two decimals ("0.80"), as on the cards of the main page.
  #
  # @param [Symbol] indicator :sv, :cv, :spi, :cpi or :cr
  # @param [CalculateEvmLogic::CalculateEvm] evm EVM
  # @param [Hash] cfg_param params (limit_* and caution_*)
  # @param [Numeric] hours hours of the unit of the table (1, or the hours of a day)
  # @return [String] html, see EvmCardHelper#evm_judged_cell
  def evm_breakdown_cell(indicator, evm, cfg_param, hours)
    evm_judged_cell(indicator, evm, cfg_param, hours: hours) do |value|
      RATIO_INDICATORS.include?(indicator) ? evm_ratio(value) : value
    end
  end

  # The name of an item of a breakdown page: a link before it for the parent issues.
  #
  # @param [String] id id of the item
  # @param [CalculateEvmLogic::CalculateEvm] evm EVM of the item (its description is the name)
  # @param [Symbol, nil] link_method helper method(id) of the link
  # @return [String] html
  def evm_breakdown_item_name(id, evm, link_method)
    safe_join([link_method && send(link_method, id), evm.description].compact, " ")
  end
end
