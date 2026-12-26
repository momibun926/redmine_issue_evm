# What the values of a page are based on: the basis date and the baseline, as two tags
# on top of the page, and the option to select the baseline.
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

  # The option of the baseline of the calculation (the latest unless another is selected).
  # A project that has baselines always uses one; without baselines, there is nothing to select.
  #
  # @param [Symbol] field name of the parameter
  # @param [ActiveRecord::Relation<Evmbaseline>] baselines selectable baselines of the project
  # @param [Integer, String, nil] baseline_id id of the baseline of the page
  # @return [String, nil] html, nil without baselines
  def evm_baseline_option(field, baselines, baseline_id)
    return if baselines.blank?

    evm_option_row(label_tag(field, l(:label_baseline_use))) do
      select_tag(field, options_from_collection_for_select(baselines, :id, :subject, baseline_id))
    end
  end

  private

  # One tag: the name in white on the color of the plugin, then the value in bold.
  def evm_basis_item(name, value, css_class)
    parts = [tag.span(name, class: "evm-basis-name"), tag.span(value, class: "evm-basis-value")]
    tag.span(safe_join(parts, " "), class: ["evm-basis-item", css_class])
  end
end
