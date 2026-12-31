# What the values of a page are based on: the basis date and the baseline, beside the title
# of the page, and the option to select the baseline.
module EvmBasisHelper
  # The title of a page that shows EVM values, with the basis date and the baseline on its right:
  # the same place on every page.
  #
  # @param [Date] basis_date basis date
  # @param [String, nil, false] baseline name of the baseline, nil when none is used ("None");
  #   false for a page that has nothing to do with the baselines (not shown)
  # @return [String] html
  def evm_title(basis_date, baseline: false)
    items = [evm_basis_item(l(:label_basis_date), format_date(basis_date), "evm-basis-date")]
    unless baseline == false
      items << evm_basis_item(l(:label_basis_baseline), baseline || l(:label_baseline_none), "evm-basis-baseline")
    end
    tag.h2(safe_join([l(:title_evm_tab), tag.span(safe_join(items, " "), class: "evm-basis")], " "), class: "evm-title")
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

  # The name of the baseline of the calculation.
  #
  # @param [Enumerable<Evmbaseline>] baselines selectable baselines of the project
  # @param [Integer, String, nil] baseline_id id of the baseline, blank when no baseline is used
  # @return [String, nil] the subject of the baseline, nil when no baseline is used
  def baseline_subject(baselines, baseline_id)
    baselines.find { |baseline| baseline.id.to_s == baseline_id.to_s }&.subject
  end

  private

  # "Name: value", the value in bold. A long value is cut by the style sheet: the title attribute has all of it.
  #
  # @param [String] name name of the item
  # @param [String] value value of the item
  # @param [String] css_class class of the item
  # @return [String] html
  def evm_basis_item(name, value, css_class)
    tag.span(safe_join(["#{name}: ", tag.strong(value)]), class: ["evm-basis-item", css_class], title: value)
  end
end
