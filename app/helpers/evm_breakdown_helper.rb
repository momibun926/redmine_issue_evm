# The helpers of the breakdown pages (by version, assignee, parent issue and tracker).
module EvmBreakdownHelper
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
