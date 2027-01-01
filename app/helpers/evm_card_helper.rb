# Cards and judgement of the EVM pages: the parts the main page is built of.
#
# - The judgement of SV, CV, SPI, CPI and CR (good, caution or late), with the
#   thresholds of the common setting (cfg_param, see EvmSettingParamBuilder).
# - A badge that tells the judgement by color, symbol and text.
# - A card: name, a large value with its unit, and a line below it.
# The colors are CSS variables of .evm-page (assets/stylesheets/issue_evm.css),
# and evm_page_class adds the color scheme of the setting.
module EvmCardHelper
  # The words of a judgement by what the indicator is about: the schedule (SV,
  # SPI), the cost (CV, CPI) or both (CR), e.g. "behind" or "over budget".
  JUDGEMENT_WORDS = { sv: :schedule, spi: :schedule, cv: :cost, cpi: :cost, cr: :overall }.freeze

  # Paths of the symbols of the badges (24x24, drawn with a stroke).
  BADGE_SYMBOLS = {
    good: ["m5 12 5 5 9-10"],
    caution: ["M12 3 2 20h20z", "M12 10v4M12 17h.01"],
    late: ["M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18z", "M12 7v6M12 17h.01"],
    changed: ["M12 5v14M5 12h14"]
  }.freeze

  # Classes of the wrapper of a page: .evm-page and the color scheme.
  #
  # @param [Hash] cfg_param params (:color_scheme)
  # @return [String] "evm-page evm-scheme-standard", ...
  def evm_page_class(cfg_param)
    scheme = cfg_param&.dig(:color_scheme).presence || Evmsetting::DEFAULT_COLOR_SCHEME
    "evm-page evm-scheme-#{scheme}"
  end

  # The heading of a section of the main page, with its explanation: a "?"
  # button opens it in a popover of the browser, which Esc, the close button
  # and a click outside close (evm_explanation_dialog.js places it).
  #
  # @param [Symbol] key name of the section (the id of the popover)
  # @param [String] title the heading
  # @param [String] explanation the explanation
  # @return [String] html
  def evm_section_head(key, title, explanation)
    id = "evm-help-#{key}"
    help = tag.button("?", type: "button", class: "evm-help", popovertarget: id,
                           "aria-label": "#{title}: #{l(:label_help)}")
    tag.div(tag.h3(title) + help, class: "evm-section-head") + evm_help_popover(id, title, explanation)
  end

  # Judgement of an indicator: late at or below limit_<indicator>, caution
  # below caution_<indicator>, good otherwise.
  #
  # @param [Symbol] indicator :sv, :cv, :spi, :cpi or :cr
  # @param [Numeric] value value of the indicator
  # @param [Hash] cfg_param params (limit_* and caution_*)
  # @return [Symbol, nil] :good, :caution or :late; nil when the value is not a number
  def evm_judgement(indicator, value, cfg_param)
    return unless value.is_a?(Numeric)
    return :late if value <= cfg_param[:"limit_#{indicator}"]
    return :caution if value < cfg_param[:"caution_#{indicator}"]

    :good
  end

  # A cell of a table of the EVM values in the colors of its judgement, the
  # same colors as the badges of the main page (and of its color scheme).
  # The value is judged in hours (the thresholds of SV and CV are in hours)
  # and shown in the unit of the table; nothing is judged before anything is
  # planned (see #evm_planned?). SPI, CPI and CR always have two decimals
  # (see #evm_ratio).
  #
  # @param [Symbol] indicator :sv, :cv, :spi, :cpi or :cr
  # @param [CalculateEvmLogic::CalculateEvm] evm EVM
  # @param [Hash] cfg_param params (limit_* and caution_*)
  # @param [Numeric] hours hours of the unit of the table (1, or the hours of a day)
  # @param [String, nil] id id of the cell
  # @return [String] html <td class="evm-cell-late">value</td> ("-" when it cannot be calculated)
  def evm_judged_cell(indicator, evm, cfg_param, hours: 1, id: nil)
    state = evm_judgement(indicator, evm.public_send(:"today_#{indicator}"), cfg_param) if evm_planned?(evm)
    value = evm.public_send(:"today_#{indicator}", hours)
    value = evm_ratio(value) if Evmsetting::RATIO_INDICATORS.include?(indicator)
    tag.td(value || "-", class: state && "evm-cell-#{state}", id: id)
  end

  # Whether the values can be judged: something is planned by the basis date (PV is not 0).
  # Before that, there is no plan to be late against. (SPI, CPI and CR are not judged either when
  # they cannot be calculated, see #evm_judgement.)
  #
  # @param [CalculateEvmLogic::CalculateEvm] evm EVM
  # @return [Boolean] true when PV is more than 0
  def evm_planned?(evm)
    evm.today_pv.to_f.positive?
  end

  # Badge of a judgement: the symbol and the text, in the color of the state.
  #
  # @param [Symbol] indicator :sv, :cv, :spi, :cpi or :cr (the words of the text)
  # @param [Symbol, nil] state :good, :caution or :late
  # @return [String, nil] html; nil without a state
  def evm_judgement_badge(indicator, state)
    return if state.nil?

    evm_badge(state, evm_judgement_text(indicator, state))
  end

  # The text of a judgement, in the words of the indicator.
  #
  # @param [Symbol] indicator :sv, :cv, :spi, :cpi or :cr
  # @param [Symbol] state :good, :caution or :late
  # @return [String] e.g. "Behind" (SV, SPI), "Over budget" (CV, CPI), "At risk" (CR)
  def evm_judgement_text(indicator, state)
    l(:"label_state_#{JUDGEMENT_WORDS.fetch(indicator)}_#{state}")
  end

  # Badge of a variance of the baseline: "changed" or "not changed".
  #
  # @param [Boolean] changed whether it has changed
  # @return [String] html
  def evm_variance_badge(changed)
    return evm_badge(:changed, l(:label_variance_changed)) if changed

    tag.span(l(:label_variance_unchanged), class: "evm-badge evm-badge-unchanged")
  end

  # A card.
  #
  # @param [String] name name of the value (BAC, SPI, ...)
  # @param [String] value the large value
  # @param [Hash] options :caption (after the name), :unit (after the value),
  #   :sub (the line below), :badge (html at the right of the name),
  #   :kind (bac, pv, ev, ac, or a judgement state: the color of the top line),
  #   :extra (html at the bottom of the card)
  # @return [String] html
  def evm_card(name, value, options = {})
    tag.div(class: ["evm-card", options[:kind] && "evm-card-#{options[:kind]}"]) do
      safe_join([evm_card_head(name, options[:caption], options[:badge]),
                 evm_card_value(value, options[:unit]),
                 evm_card_sub(options[:sub]),
                 options[:extra]].compact)
    end
  end

  # Hours shown in the unit of the setting, and the other unit below:
  # [value, unit, the other value with its unit].
  #
  # @param [Numeric] hours value in hours
  # @param [Numeric] working_hours basis hours of a day
  # @param [String] display_unit "hour" or "day"
  # @return [Array] e.g. ["420", "h", "52.5 days"] or ["52.5", "days", "420 h"]
  def evm_hours_and_days(hours, working_hours, display_unit)
    hour_text = evm_number(hours)
    return [hour_text, "h", nil] unless working_hours.to_f.positive?

    day_text = evm_number(hours.to_f / working_hours)
    day_unit = l(:label_day_plural)
    display_unit == "day" ? [day_text, day_unit, "#{hour_text} h"] : [hour_text, "h", "#{day_text} #{day_unit}"]
  end

  # A number rounded to one decimal, without the decimal of a whole number.
  #
  # @param [Numeric] value number
  # @return [String] e.g. "420", "52.5", "-6.9"
  def evm_number(value)
    rounded = value.to_f.round(1)
    (rounded % 1).zero? ? rounded.to_i.to_s : rounded.to_s
  end

  # A ratio (SPI, CPI, CR) with two decimals.
  #
  # @param [Numeric] value ratio
  # @return [String] e.g. "0.95", "1.00"; "-" when it is not a number
  def evm_ratio(value)
    value.is_a?(Numeric) ? format("%.2f", value) : "-"
  end

  private

  # The explanation of a section: its title, a close button and the text.
  #
  # @param [String] id id of the popover
  # @param [String] title the heading
  # @param [String] explanation the explanation
  # @return [String] html
  def evm_help_popover(id, title, explanation)
    close = tag.button("\u00d7", type: "button", class: "evm-help-close", popovertarget: id,
                                 popovertargetaction: "hide", "aria-label": l(:label_close))
    head = tag.div(tag.strong(title) + close, class: "evm-help-pop-head")
    tag.div(head + tag.p(explanation), class: "evm-help-pop", id: id, popover: "auto")
  end

  # A badge: the symbol and the text.
  #
  # @param [Symbol] kind a key of BADGE_SYMBOLS (the class and the symbol)
  # @param [String] text text
  # @return [String] html
  def evm_badge(kind, text)
    tag.span(class: "evm-badge evm-badge-#{kind}") do
      safe_join([evm_badge_symbol(kind), text])
    end
  end

  # The symbol of a badge (SVG).
  #
  # @param [Symbol] kind a key of BADGE_SYMBOLS
  # @return [String] html
  def evm_badge_symbol(kind)
    tag.svg(viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": 3,
            "stroke-linecap": "round", "stroke-linejoin": "round", "aria-hidden": true) do
      safe_join(BADGE_SYMBOLS.fetch(kind).map { |path| tag.path(d: path) })
    end
  end

  # The head of a card: the name, the caption and the badge.
  #
  # @param [String] name name of the value
  # @param [String, nil] caption text after the name
  # @param [String, nil] badge html at the right
  # @return [String] html
  def evm_card_head(name, caption, badge)
    tag.div(class: "evm-card-head") do
      label = tag.span { safe_join([tag.span(name, class: "evm-card-name"), caption.presence], " ") }
      safe_join([label, badge].compact)
    end
  end

  # The large value of a card, with its unit.
  #
  # @param [String] value the value
  # @param [String, nil] unit unit
  # @return [String] html
  def evm_card_value(value, unit)
    tag.div(class: "evm-card-value") do
      unit.blank? ? value : safe_join([value, tag.span(" #{unit}", class: "evm-card-unit")])
    end
  end

  # The line below the value of a card.
  #
  # @param [String, nil] sub the line
  # @return [String, nil] html, nil when there is none
  def evm_card_sub(sub)
    tag.div(sub, class: "evm-card-sub") if sub.present?
  end
end
