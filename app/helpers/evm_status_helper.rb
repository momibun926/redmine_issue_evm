# The middle part of the main page: the current status against the plan
# (cards of SV, CV, SPI, CPI and CR with their judgement, and the links to
# find the causes).
module EvmStatusHelper
  # Indicators of the cards, with the hours (SV, CV) first.
  STATUS_INDICATORS = %i[sv cv spi cpi cr].freeze
  # The pages of the issues of the rows of the cards of SV and CV (their names
  # and icons are in CommonHelper::INVESTIGATION_NAV).
  RISK_PAGES = { sv: :evmincompletes, cv: :evmoverruns }.freeze

  # The cards of SV, CV, SPI, CPI and CR.
  #
  # @param [CalculateEvmLogic::CalculateEvm] project_evm EVM of the project
  # @param [Hash] cfg_param params (thresholds, :working_hours, :display_unit)
  # @param [EvmHiddenRisks] hidden_risks the delays and overruns shown on the cards of SV and CV
  # @param [Project] project project, for the links of the rows to the lists of their issues
  # @return [String] html
  def status_cards(project_evm, cfg_param, hidden_risks, project)
    cards = STATUS_INDICATORS.map do |indicator|
      status_card(indicator, project_evm, cfg_param) do |state|
        hidden_risk_rows(indicator, hidden_risks, state, cfg_param, project)
      end
    end
    tag.div(safe_join(cards), class: "evm-cards evm-cards-status")
  end

  # A card of an indicator, with its judgement. The rows at the bottom of the
  # card depend on the judgement, so the block is given it and returns them.
  #
  # @param [Symbol] indicator :sv, :cv, :spi, :cpi or :cr
  # @param [CalculateEvmLogic::CalculateEvm] project_evm EVM of the project
  # @param [Hash] cfg_param params
  # @yieldparam [Symbol, nil] state judgement of the card
  # @yieldreturn [String, nil] html at the bottom of the card
  # @return [String] html
  def status_card(indicator, project_evm, cfg_param)
    value = project_evm.public_send(:"today_#{indicator}")
    state = evm_judgement(indicator, value, cfg_param) if evm_planned?(project_evm)
    shown, unit, sub = status_card_value(indicator, value, cfg_param)
    evm_card(indicator.to_s.upcase, shown, caption: l(:"label_caption_#{indicator}"), unit: unit, sub: sub,
                                           badge: evm_judgement_badge(indicator, state), kind: state,
                                           extra: (yield(state) if block_given?))
  end

  # The rows of the delays (SV) or the overruns (CV) that the total can hide:
  # the count of the issues and their hours, in the unit of the setting. When
  # the card is judged good but there is such an issue, the row stands out:
  # the total looks good only because others offset it. When the card is
  # judged caution or late, it warns already, and the rows are plain.
  # The name of a row links to its list on the page of the issues of the card.
  #
  # @param [Symbol] indicator indicator of the card
  # @param [EvmHiddenRisks] hidden_risks the delays and overruns
  # @param [Symbol, nil] state judgement of the card
  # @param [Hash] cfg_param params (:working_hours, :display_unit; the basis date and the baseline go along)
  # @param [Project] project project
  # @return [String, nil] html, nil when the card has no group (SPI, CPI, CR)
  def hidden_risk_rows(indicator, hidden_risks, state, cfg_param, project)
    groups = hidden_risks.groups_of(indicator)
    return nil if groups.empty?

    rows = groups.map do |name, group|
      link = evm_page_link(RISK_PAGES[indicator], project, cfg_param, anchor: "evm-risk-#{name}") do
        l(:"label_risk_#{name}")
      end
      tag.div(safe_join([tag.span(link, class: "evm-risk-name"), hidden_risk_amount(group, cfg_param)]),
              class: ["evm-risk", hidden_risk_kind(group, state)], data: { risk: name })
    end
    tag.div(safe_join(rows), class: "evm-risks")
  end

  # The count and the hours of a row of the hidden risks.
  #
  # @param [EvmHiddenRisks::Group] group group of the row
  # @param [Hash] cfg_param params (:working_hours, :display_unit)
  # @return [String] html
  def hidden_risk_amount(group, cfg_param)
    shown, unit, = evm_hours_and_days(group.hours, cfg_param[:working_hours], cfg_param[:display_unit])
    tag.span(safe_join([l(:label_risk_count, count: group.count), "#{shown} #{unit}"], " "), class: "evm-risk-amount")
  end

  # The look of a row of the hidden risks: faint when it has no issue, standing out when the card
  # is judged good although it has some, plain otherwise.
  #
  # @param [EvmHiddenRisks::Group] group group of the row
  # @param [Symbol, nil] state judgement of the card
  # @return [String, nil] class of the row
  def hidden_risk_kind(group, state)
    return "evm-risk-none" unless group.any?

    "evm-risk-alert" if state == :good
  end

  # The value of a card: the hours in the unit of the setting (the other unit
  # below), or the ratio with its threshold below.
  #
  # @param [Symbol] indicator :sv, :cv, :spi, :cpi or :cr
  # @param [Numeric] value value of the indicator (hours for SV and CV)
  # @param [Hash] cfg_param params (:working_hours, :display_unit, limit_*)
  # @return [Array] value, unit and the line below
  def status_card_value(indicator, value, cfg_param)
    if Evmsetting::HOUR_INDICATORS.include?(indicator)
      evm_hours_and_days(value, cfg_param[:working_hours], cfg_param[:display_unit])
    else
      [evm_ratio(value), nil, l(:label_threshold_value, value: evm_ratio(cfg_param[:"limit_#{indicator}"]))]
    end
  end

  # The links to the pages of the issues of the rows of the cards: the issues
  # not started or not finished (SV) and the issues over their estimate (CV),
  # each with the count of the issues of its rows, as the cards count them.
  #
  # @param [Project] project project
  # @param [Hash] cfg_param params (the basis date and the baseline go along)
  # @param [EvmHiddenRisks] hidden_risks the issues of the rows
  # @return [String] html
  def risk_issues_links(project, cfg_param, hidden_risks)
    links = RISK_PAGES.map do |indicator, controller|
      count = hidden_risks.groups_of(indicator).values.sum(&:count)
      evm_page_link(controller, project, cfg_param) do
        shown = tag.span(l(:label_risk_count, count: count), class: count.positive? ? "evm-count-late" : "evm-count")
        safe_join([l(CommonHelper::INVESTIGATION_NAV[controller].first), shown, "›"], " ")
      end
    end
    safe_join(links, " ")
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
  # @param [String, nil] anchor the place on the page to go to
  # @return [String] html
  def evm_page_link(controller, project, cfg_param, anchor: nil, &)
    url = { controller: controller, action: :index, project_id: project, params: evm_params_from_here(cfg_param),
            anchor: anchor }
    link_to(url.compact, &)
  end
end
