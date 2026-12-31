# The upper part of the main page, below the cards: the card of the baseline
# variance (what has changed against the baseline, each change leading to the
# difference, with the link to a new baseline) and the links of the plan (the excluded
# issues, and the history of the baselines).
module EvmPlanHelper
  # The card of the baseline variance, with the look of the project period card
  # and the full width: the baseline compared with, and below it BAC, the due
  # date and the schedule (each: changed or not, and by how much). An item that
  # has changed is a link to the differences, as the rows of the cards of SV and CV.
  # When any of them has changed, the plan needs correcting (a new baseline,
  # or the issues added taken out): the top line of the card has the color of
  # "late", and a warning icon is before the name.
  #
  # @param [CalculateEvmLogic::CalculateEvm] project_evm EVM of the project (with a baseline)
  # @param [Hash] amounts EvmBaselineVariance#baseline_variance_amounts
  # @param [ActiveRecord::Relation] selectable_baseline baselines of the project
  # @param [Hash] cfg_param params (:baseline_id, :display_unit)
  # @param [Hash] options :links the links at the bottom of the card (see
  #   #baseline_card_links), :difference the url of the differences (see #baseline_difference_path)
  # @return [String] html
  def baseline_variance_card(project_evm, amounts, selectable_baseline, cfg_param, options = {})
    href = options[:difference]
    items = [bac_variance_item(amounts, cfg_param[:display_unit], href),
             due_date_variance_item(project_evm, amounts, href),
             baseline_variance_item(l(:indicator_schedule), amounts[:schedule_changed], href: href)]
    compared = l(:label_compared_with, name: baseline_subject(selectable_baseline, cfg_param[:baseline_id]))
    note = tag.span(compared, class: "evm-note")
    baseline_card(safe_join(items, " "), changed: amounts[:changed], note: note, links: options.fetch(:links, []))
  end

  # The warning band of the parent issues that hold estimated time: a parent issue is a
  # heading for its children, so its hours should be on the children. The hours are
  # counted as they are; the band leads to the issues. Nothing when there is none.
  #
  # @param [Project] project project
  # @param [Hash] cfg_param params (the basis date and the baseline go along)
  # @param [Hash] summary parent_hours_summary: count and hours
  # @return [String, nil] html
  def parent_hours_band(project, cfg_param, summary)
    return if summary.blank? || summary[:count].to_i.zero?

    items = [tag.strong(l(:label_parent_hours_alert)), tag.span(parent_hours_text(summary), class: "evm-note"),
             evm_page_link(:evmparenthours, project, cfg_param) { "#{l(:label_parent_hours_show)} ›" }]
    tag.div(safe_join(items, " "), class: "evm-band evm-band-warn", role: "alert")
  end

  # The count and the total hours of the parent issues that hold estimated time
  # (the warning band of the main page and the page of the issues).
  #
  # @param [Hash] summary parent_hours_summary: count and hours
  # @return [String] e.g. "2 issue(s), 10 h in total."
  def parent_hours_text(summary)
    hours = number_with_precision(summary[:hours], precision: 1, strip_insignificant_zeros: true)
    l(:text_parent_hours_alert, count: summary[:count], hours: "#{hours} h")
  end

  # The card of a project without baselines (shown when a baseline can be made).
  #
  # @param [Array<String>] links the links of the card (see #baseline_card_links)
  # @return [String] html
  def baseline_not_used_card(links = [])
    baseline_card(l(:label_baseline_not_used), links: links)
  end

  # The links at the bottom of the card of the baseline: a new baseline (for
  # those who have the permission).
  #
  # @param [Project] project project
  # @return [Array<String>] links, the ones that are not shown left out
  def baseline_card_links(project)
    [new_baseline_link(project)].compact
  end

  # The url of the page of the differences from the baseline.
  #
  # @param [Project] project project
  # @param [Hash] cfg_param params (the basis date and the baseline go along)
  # @return [String] url
  def baseline_difference_path(project, cfg_param)
    url_for(controller: :evmbaselinediffdetails, action: :index, project_id: project,
            params: evm_params_from_here(cfg_param), only_path: true)
  end

  # The links to a new baseline and to the baselines, for those who have the
  # permission. "Back" there comes back to the page of the link (back_url).
  #
  # @param [Project] project project
  # @param [Boolean] icons with an icon, as the links at the top right of the sub pages
  # @return [Array<String>] links, the ones that are not shown left out
  def baseline_manage_links(project, icons: false)
    [new_baseline_link(project, icons: icons), baseline_history_link(project, icons: icons)].compact
  end

  # The link to a new baseline, for those who have the permission.
  #
  # @param [Project] project project
  # @param [Boolean] icons with an icon
  # @return [String, nil] html
  def new_baseline_link(project, icons: false)
    text = icons ? sprite_icon("add", l(:label_baseline_create)) : l(:label_baseline_create)
    link_to_if_authorized(text, { controller: :evmbaselines, action: :new, project_id: project, **evm_here_params },
                          class: baseline_link_class("evm-new-baseline-link", "add", icons))
  end

  # The link to the baselines, for those who may see them.
  #
  # @param [Project] project project
  # @param [Boolean] icons with an icon, otherwise with an arrow (a row of links)
  # @return [String, nil] html
  def baseline_history_link(project, icons: false)
    name = l(:label_nav_baseline_history)
    text = icons ? sprite_icon("list", name) : "#{name} ›"
    link_to_if_authorized(text, { controller: :evmbaselines, action: :index, project_id: project, **evm_here_params },
                          class: baseline_link_class("evm-baselines-link", "list", icons))
  end

  # One item of the baseline variance card: the name, the badge and the amount.
  # A changed one with a url is a link to it, with the look of a row of the cards
  # of SV and CV that has issues.
  #
  # @param [String] name name of the item
  # @param [Boolean] changed whether it has changed
  # @param [String, nil] amount the amount (bold), shown after a change
  # @param [String, nil] note the note after the amount
  # @param [String, nil] href url of the differences
  # @return [String] html
  def baseline_variance_item(name, changed, amount = nil, note = nil, href: nil)
    linked = changed && href
    parts = [linked ? tag.span(name, class: "evm-baseline-name") : name, evm_variance_badge(changed)]
    parts += [tag.strong(amount), note.present? ? tag.span(note, class: "evm-note") : nil] if changed && amount.present?
    content = safe_join(parts.compact, " ")
    return tag.span(content, class: "evm-baseline-item") unless linked

    link_to(content, href, class: "evm-baseline-item evm-risk-alert evm-variance-link")
  end

  # Amount of the BAC variance in the unit of the setting, and the other unit:
  # ["+40 h", "(+5 days)"].
  #
  # @param [Hash] amounts EvmBaselineVariance#baseline_variance_amounts
  # @param [String] display_unit "hour" or "day"
  # @return [Array] the amount and the note (nil without the days)
  def bac_variance_amount(amounts, display_unit)
    hours = "#{signed_number(amounts[:bac_hours])} h"
    return [hours, nil] if amounts[:bac_days].nil?

    days = "#{signed_number(amounts[:bac_days])} #{l(:label_day_plural)}"
    display_unit == "day" ? [days, "(#{hours})"] : [hours, "(#{days})"]
  end

  private

  # The card of the baseline: the name on top, the content below it.
  #
  # @param [String] content the content
  # @param [Boolean] changed whether the plan has changed against the baseline
  # @param [String, nil] note html after the name
  # @param [Array<String>] links the links at the bottom of the card
  # @return [String] html
  def baseline_card(content, changed: false, note: nil, links: [])
    name = tag.span(l(:indicator_baseline_variance), class: "evm-card-name")
    title = tag.span(safe_join([(baseline_changed_icon if changed), name, note].compact, " "),
                     class: "evm-baseline-title")
    body = [tag.div(title, class: "evm-card-head"), baseline_card_body(content), baseline_link_rows(links)]
    tag.div(safe_join(body.compact), class: ["evm-card", "evm-baseline-card", ("evm-card-late" if changed)])
  end

  # @param [String] content the items of the card
  # @return [String] html
  def baseline_card_body(content)
    tag.div(content, class: "evm-card-sub evm-baseline-items")
  end

  # @param [Array<String>] links the links of the card
  # @return [String, nil] html, nil without links
  def baseline_link_rows(links)
    tag.div(safe_join(links, " "), class: "evm-card-links") if links.any?
  end

  # The warning icon of the card when the plan has changed against the baseline,
  # with its text for screen readers (and as a tooltip).
  def baseline_changed_icon
    text = l(:label_baseline_changed_alert)
    tag.span(safe_join([sprite_icon("warning"), tag.span(text, class: "hidden-for-sighted")]),
             class: "evm-baseline-icon", title: text)
  end

  # The item of BAC: the hours or days it moved, in the unit of the setting.
  #
  # @param [Hash] amounts EvmBaselineVariance#baseline_variance_amounts
  # @param [String] display_unit "hour" or "day"
  # @param [String, nil] href url of the differences
  # @return [String] html
  def bac_variance_item(amounts, display_unit, href)
    amount, note = bac_variance_amount(amounts, display_unit)
    baseline_variance_item(l(:indicator_bac), amounts[:bac_changed], amount, note, href: href)
  end

  # The item of the due date: the days it moved, and the two dates.
  #
  # @param [CalculateEvmLogic::CalculateEvm] project_evm EVM of the project (with a baseline)
  # @param [Hash] amounts EvmBaselineVariance#baseline_variance_amounts
  # @param [String, nil] href url of the differences
  # @return [String] html
  def due_date_variance_item(project_evm, amounts, href)
    dates = l(:label_due_date_change, before: format_date(project_evm.pv_baseline.due_date),
                                      after: format_date(project_evm.pv_actual.due_date))
    baseline_variance_item(l(:indicator_due_date), amounts[:due_date_changed],
                           "#{signed_number(amounts[:due_date_days])} #{l(:label_day_plural)}", "(#{dates})",
                           href: href)
  end

  # The class of a link to the baselines (the icon links have the classes of Redmine for them).
  #
  # @param [String] name class of the link itself
  # @param [String] icon name of the icon
  # @param [Boolean] icons whether the link has the icon
  # @return [String, Array<String>] class(es)
  def baseline_link_class(name, icon, icons)
    icons ? ["icon", "icon-#{icon}", name] : name
  end
end
