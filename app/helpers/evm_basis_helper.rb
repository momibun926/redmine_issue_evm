# What the values of a page are based on: the basis date and the baseline, as two tags
# on top of the page.
module EvmBasisHelper
  # The tags of the basis date and of the baseline.
  #
  # @param [Date] basis_date basis date
  # @param [String, nil, false] baseline name of the baseline, nil when none is used ("None");
  #   false for a page that has nothing to do with the baselines (no tag)
  # @return [String] html
  def evm_basis(basis_date, baseline: false)
    items = [evm_basis_item(l(:label_basis_date), format_date(basis_date), "evm-basis-date")]
    unless baseline == false
      items << evm_basis_item(l(:label_basis_baseline), baseline || l(:label_baseline_none), "evm-basis-baseline")
    end
    tag.div(safe_join(items, " "), class: "evm-basis")
  end

  private

  # One tag: the name in white on the color of the plugin, then the value in bold.
  def evm_basis_item(name, value, css_class)
    parts = [tag.span(name, class: "evm-basis-name"), tag.span(value, class: "evm-basis-value")]
    tag.span(safe_join(parts, " "), class: ["evm-basis-item", css_class])
  end
end
