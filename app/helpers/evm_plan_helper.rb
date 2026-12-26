# The upper part of the main page, below the cards: the card of the baseline
# variance (what has changed against the baseline) and the links of the plan
# (the excluded issues, and the baselines).
module EvmPlanHelper
  # The card of the baseline variance, with the look of the project period card
  # and the full width: the baseline compared with, and below it BAC, the due
  # date and the schedule (each: changed or not, and by how much).
  # When any of them has changed, the plan needs correcting (a new baseline,
  # or the issues added taken out): the top line of the card has the color of
  # "late", and a warning icon is before the name.
  #
  # @param [CalculateEvmLogic::CalculateEvm] project_evm EVM of the project (with a baseline)
  # @param [Hash] amounts EvmBaselineVariance#baseline_variance_amounts
  # @param [ActiveRecord::Relation] selectable_baseline baselines of the project
  # @param [Hash] cfg_param params (:baseline_id, :display_unit)
  # @return [String] html
  def baseline_variance_card(project_evm, amounts, selectable_baseline, cfg_param)
    items = [bac_variance_item(amounts, cfg_param[:display_unit]),
             due_date_variance_item(project_evm, amounts),
             baseline_variance_item(l(:indicator_schedule), amounts[:schedule_changed])]
    note = tag.span(compared_baseline_text(selectable_baseline, cfg_param[:baseline_id]), class: "evm-note")
    baseline_card(safe_join(items, " "), changed: amounts[:changed], note: note)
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
  # @return [String] html
  def baseline_not_used_card
    baseline_card(l(:label_baseline_not_used))
  end

  # The links to the baselines: the difference from the baseline (when one is
  # used), a new baseline and the baselines. The last two only for those who
  # have the permission.
  #
  # @param [Project] project project
  # @param [CalculateEvmLogic::CalculateEvm] project_evm EVM of the project
  # @param [Hash] cfg_param params (the basis date and the baseline go along)
  # @return [Array<String>] links, the ones that are not shown left out
  def baseline_links(project, project_evm, cfg_param)
    variance = (variance_link(project, cfg_param) if project_evm.pv_baseline)
    [variance, *baseline_manage_links(project)].compact
  end

  # The links to a new baseline and to the baselines, for those who have the
  # permission. "Back" there comes back to the page of the link (back_url).
  #
  # @param [Project] project project
  # @param [Boolean] icons with an icon, as the links at the top right of the sub pages
  # @return [Array<String>] links, the ones that are not shown left out
  def baseline_manage_links(project, icons: false)
    here = evm_here_params
    created = link_to_if_authorized(baseline_link_text(:label_baseline_create, "add", icons),
                                    { controller: :evmbaselines, action: :new, project_id: project, **here },
                                    class: baseline_link_class("evm-new-baseline-link", "add", icons))
    listed = link_to_if_authorized(baseline_link_text(:label_nav_baseline_history, "list", icons),
                                   { controller: :evmbaselines, action: :index, project_id: project, **here },
                                   class: baseline_link_class("evm-baselines-link", "list", icons))
    [created, listed].compact
  end

  # One item of the baseline variance card: the name, the badge and the amount.
  #
  # @param [String] name name of the item
  # @param [Boolean] changed whether it has changed
  # @param [String, nil] amount the amount (bold), shown after a change
  # @param [String, nil] note the note after the amount
  # @return [String] html
  def baseline_variance_item(name, changed, amount = nil, note = nil)
    parts = [name, evm_variance_badge(changed)]
    parts += [tag.strong(amount), note.present? ? tag.span(note, class: "evm-note") : nil] if changed && amount.present?
    tag.span(safe_join(parts.compact, " "), class: "evm-baseline-item")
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

  # The note after the name of the card: the baseline compared with.
  def compared_baseline_text(selectable_baseline, baseline_id)
    baseline = selectable_baseline.find { |item| item.id.to_s == baseline_id.to_s }
    l(:label_compared_with, name: baseline&.subject)
  end

  # The card of the baseline: the name on top, the content below it.
  #
  # @param [String] content the content
  # @param [Boolean] changed whether the plan has changed against the baseline
  # @param [String, nil] note html after the name
  # @return [String] html
  def baseline_card(content, changed: false, note: nil)
    name = tag.span(l(:indicator_baseline_variance), class: "evm-card-name")
    title = tag.span(safe_join([(baseline_changed_icon if changed), name, note].compact, " "),
                     class: "evm-baseline-title")
    tag.div(tag.div(title, class: "evm-card-head") + tag.div(content, class: "evm-card-sub evm-baseline-items"),
            class: ["evm-card", "evm-baseline-card", ("evm-card-late" if changed)])
  end

  # The warning icon of the card when the plan has changed against the baseline,
  # with its text for screen readers (and as a tooltip).
  def baseline_changed_icon
    text = l(:label_baseline_changed_alert)
    tag.span(safe_join([sprite_icon("warning"), tag.span(text, class: "hidden-for-sighted")]),
             class: "evm-baseline-icon", title: text)
  end

  # The link to the page of the differences from the baseline.
  def variance_link(project, cfg_param)
    link_to("#{l(:more_difference_details)} ›",
            { controller: :evmbaselinediffdetails, action: :index, project_id: project,
              params: evm_params_from_here(cfg_param) },
            class: "evm-variance-link")
  end

  # The item of BAC: the hours or days it moved, in the unit of the setting.
  def bac_variance_item(amounts, display_unit)
    amount, note = bac_variance_amount(amounts, display_unit)
    baseline_variance_item(l(:indicator_bac), amounts[:bac_changed], amount, note)
  end

  # The item of the due date: the days it moved, and the two dates.
  def due_date_variance_item(project_evm, amounts)
    dates = l(:label_due_date_change, before: format_date(project_evm.pv_baseline.due_date),
                                      after: format_date(project_evm.pv_actual.due_date))
    baseline_variance_item(l(:indicator_due_date), amounts[:due_date_changed],
                           "#{signed_number(amounts[:due_date_days])} #{l(:label_day_plural)}", "(#{dates})")
  end

  # The text of a link to the baselines: an icon and the name, or the name and an arrow.
  def baseline_link_text(label, icon, icons)
    icons ? sprite_icon(icon, l(label)) : "#{l(label)} ›"
  end

  # The class of a link to the baselines (the icon links have the classes of Redmine for them).
  def baseline_link_class(name, icon, icons)
    icons ? ["icon", "icon-#{icon}", name] : name
  end
end
