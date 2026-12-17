# The middle part of the main page: the current status against the plan
# (cards of SV, CV, SPI, CPI and CR with their judgement, and the links to
# find the causes).
module EvmStatusHelper
  # Indicators of the cards, with the hours (SV, CV) first.
  STATUS_INDICATORS = %i[sv cv spi cpi cr].freeze

  # The cards of SV, CV, SPI, CPI and CR.
  #
  # @param [CalculateEvm] project_evm EVM of the project
  # @param [Hash] cfg_param params (thresholds, :working_hours, :display_unit)
  # @return [String] html
  def status_cards(project_evm, cfg_param)
    cards = STATUS_INDICATORS.map { |indicator| status_card(indicator, project_evm, cfg_param) }
    tag.div(safe_join(cards), class: "evm-cards evm-cards-status")
  end

  # A card of an indicator, with its judgement.
  #
  # @param [Symbol] indicator :sv, :cv, :spi, :cpi or :cr
  # @param [CalculateEvm] project_evm EVM of the project
  # @param [Hash] cfg_param params
  # @return [String] html
  def status_card(indicator, project_evm, cfg_param)
    value = project_evm.public_send(:"today_#{indicator}")
    state = evm_judgement(indicator, value, cfg_param) if evm_planned?(project_evm)
    shown, unit, sub = status_card_value(indicator, value, cfg_param)
    evm_card(indicator.to_s.upcase, shown, caption: l(:"label_caption_#{indicator}"), unit: unit, sub: sub,
                                           badge: evm_judgement_badge(indicator, state), kind: state)
  end

  # The value of a card: the hours in the unit of the setting (the other unit
  # below), or the ratio with its threshold below.
  #
  # @return [Array] value, unit and the line below
  def status_card_value(indicator, value, cfg_param)
    if Evmsetting::HOUR_INDICATORS.include?(indicator)
      evm_hours_and_days(value, cfg_param[:working_hours], cfg_param[:display_unit])
    else
      [evm_ratio(value), nil, l(:label_threshold_value, value: evm_ratio(cfg_param[:"limit_#{indicator}"]))]
    end
  end

  # The link to the incomplete issues, with the count of the overdue ones.
  #
  # @param [Project] project project
  # @param [Hash] cfg_param params (the basis date and the baseline go along)
  # @param [Integer] overdue_count count of the overdue issues
  # @return [String] html
  def incomplete_issues_link(project, cfg_param, overdue_count)
    kind = overdue_count.positive? ? "evm-count-late" : "evm-count"
    evm_page_link(:evmincompletes, project, cfg_param) do
      count = tag.span(l(:label_overdue_count, count: overdue_count), class: kind)
      safe_join([l(:label_nav_incomplete), count, "›"], " ")
    end
  end

  # The link to the issues excluded from the calculation, with their count.
  #
  # @param [Project] project project
  # @param [Hash] cfg_param params
  # @param [Integer] count count of the excluded issues
  # @return [String] html
  def exclude_issues_link(project, cfg_param, count)
    evm_page_link(:evmexcludes, project, cfg_param) do
      safe_join([l(:label_nav_exclude), tag.span(count.to_i, class: "evm-count"), "›"], " ")
    end
  end

  # The links to the breakdown pages (CommonHelper::BREAKDOWN_NAV, the same
  # four as the switch at the top right of those pages), with the count of
  # their items.
  #
  # @param [Project] project project
  # @param [Hash] cfg_param params
  # @param [Hash] counts controller => count of the items
  # @return [String] html
  def breakdown_links(project, cfg_param, counts)
    links = CommonHelper::BREAKDOWN_NAV.map do |controller, (label, _icon, _plugin)|
      evm_page_link(controller, project, cfg_param) do
        safe_join([l(label), tag.span(counts[controller].to_i, class: "evm-count"), "›"], " ")
      end
    end
    safe_join(links)
  end

  # A link from the main page to another page of the plugin (the block gives its
  # content): it carries the basis date, the baseline and the main page (back_url).
  #
  # @param [Symbol] controller controller of the page
  # @param [Project] project project
  # @param [Hash] cfg_param params
  # @return [String] html
  def evm_page_link(controller, project, cfg_param, &)
    link_to({ controller: controller, action: :index, project_id: project, params: evm_params_from_here(cfg_param) }, &)
  end
end
