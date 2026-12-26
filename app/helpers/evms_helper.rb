# evms helper: the helpers of the main page (with EvmStatusHelper and EvmPlanHelper).
module EvmsHelper
  include CommonHelper
  include EvmStatusHelper
  include EvmPlanHelper

  # The terms of the explanation dialog (evms/_explanation), one box for each
  # group: the term (an abbreviation as it is, a symbol the key of its name)
  # and the key of its explanation. The groups are those of the
  # indicator table (the value on the basis date, the variance, the
  # performance and the forecast).
  EXPLANATION_GROUPS = {
    basis: { "BAC" => :explanation_bac, indicator_complete_ev: :explanation_complete,
             "PV" => :explanation_pv, "EV" => :explanation_ev, "AC" => :explanation_ac,
             "SAC" => :explanation_sac, "ES" => :explanation_es, "AT" => :explanation_at },
    difference: { "SV" => :explanation_sv, "CV" => :explanation_cv, "TV" => :explanation_tv },
    performance: { "SPI" => :explanation_spi, "CPI" => :explanation_cpi, "CR" => :explanation_cr,
                   "TPI" => :explanation_tpi },
    forecast: { "EAC" => :explanation_eac, "TEAC" => :explanation_teac, "ETC" => :explanation_etc,
                "VAC" => :explanation_vac, "TVAC" => :explanation_tvac,
                "DELAY" => :explanation_difference_end_date }
  }.freeze

  # The name of a term of the explanation dialog: an abbreviation (BAC, PV, ...)
  # as it is, a symbol translated (the columns whose header is a word).
  #
  # @param [String, Symbol] term term of EXPLANATION_GROUPS
  # @return [String] name
  def evm_explanation_term(term)
    term.is_a?(Symbol) ? l(term) : term
  end

  # The name of the baseline of the calculation, in bold, on top of the tables and the chart.
  #
  # @param [ActiveRecord::Relation<Evmbaseline>] baseline selectable baselines of the project
  # @param [Integer, String, nil] baseline_id baseline id, blank when no baseline is used
  # @return [String] html
  def used_baseline_tag(baseline, baseline_id)
    tag.strong(used_baseline_name(baseline, baseline_id), class: "used-baseline")
  end

  # Get used baseline name
  #
  # @param [ActiveRecord::Relation<Evmbaseline>] baseline selectable baselines of the project
  # @param [Integer, String, nil] baseline_id baseline id, blank when no baseline is used
  # @return [String] "Baseline name : subject of the baseline", or "none" in place of the subject
  def used_baseline_name(baseline, baseline_id)
    "#{l(:label_baseline)} : #{baseline_subject(baseline, baseline_id)}"
  end

  # The line on top of the main page: the basis date and the baseline of the values,
  # as on the pages of the issues (common/_risk_issues_head).
  #
  # @param [ActiveRecord::Relation<Evmbaseline>] baseline selectable baselines of the project
  # @param [Hash] cfg_param params (:basis_date, :baseline_id)
  # @return [String] html
  def basis_of_values(baseline, cfg_param)
    name = tag.span(l(:label_risk_baseline, name: baseline_subject(baseline, cfg_param[:baseline_id])),
                    class: "evm-risk-baseline")
    tag.p(safe_join(["#{l(:label_basis_date)}: #{format_date(cfg_param[:basis_date])}", name], " "), class: "evm-basis")
  end

  # @param [ActiveRecord::Relation<Evmbaseline>] baseline selectable baselines of the project
  # @param [Integer, String, nil] baseline_id baseline id, blank when no baseline is used
  # @return [String] the subject of the baseline, or "none"
  def baseline_subject(baseline, baseline_id)
    baseline_id.present? ? baseline.find(baseline_id).subject : l(:label_baseline_none)
  end

  # The cards of the plan overview: the project period first, then BAC, PV,
  # EV and AC in the unit of the setting (the other unit below).
  #
  # @param [CalculateEvmLogic::CalculateEvm] project_evm EVM of the project
  # @param [Hash] project_metrics IssueDataFetcher#project_metrics
  # @param [Hash] cfg_param params (:working_hours, :display_unit)
  # @return [String] html
  def plan_overview_cards(project_evm, project_metrics, cfg_param)
    cards = %i[bac pv ev ac].map { |name| plan_value_card(name, project_evm, cfg_param) }
    tag.div(safe_join([project_period_card(project_metrics)] + cards), class: "evm-cards evm-cards-plan")
  end

  # A card of BAC, PV, EV or AC.
  #
  # @param [Symbol] name :bac, :pv, :ev or :ac
  # @param [CalculateEvmLogic::CalculateEvm] project_evm EVM of the project
  # @param [Hash] cfg_param params (:working_hours, :display_unit)
  # @return [String] html
  def plan_value_card(name, project_evm, cfg_param)
    hours = name == :bac ? project_evm.bac : project_evm.public_send(:"today_#{name}")
    value, unit, sub = evm_hours_and_days(hours, cfg_param[:working_hours], cfg_param[:display_unit])
    sub = [sub, l(:label_completion_rate, value: project_evm.complete_ev)].compact.join(" · ") if name == :ev
    evm_card(name.to_s.upcase, value, caption: l(:"label_caption_#{name}"), unit: unit, sub: sub, kind: name)
  end

  # The card of the project period: the planned dates, the days to the due
  # date and the target issues.
  #
  # @param [Hash] project_metrics IssueDataFetcher#project_metrics
  # @return [String] html
  def project_period_card(project_metrics)
    tag.div(class: "evm-card evm-card-period") do
      safe_join([tag.div(tag.span(l(:indicator_duration), class: "evm-card-name"), class: "evm-card-head"),
                 tag.div(project_period_text(project_metrics), class: "evm-card-value evm-card-value-text"),
                 tag.div(project_period_sub(project_metrics), class: "evm-card-sub")])
    end
  end

  # @param [Hash] project_metrics IssueDataFetcher#project_metrics
  # @return [String] "start date – due date"
  def project_period_text(project_metrics)
    "#{format_date(project_metrics[:plan_start_date])} – #{format_date(project_metrics[:plan_due_date])}"
  end

  # @param [Hash] project_metrics IssueDataFetcher#project_metrics
  # @return [String] the days to the due date and the target issues
  def project_period_sub(project_metrics)
    [l(:label_days_to_due, count: project_metrics[:due_date_difference]),
     l(:label_target_issues, target: project_metrics[:target_issue_ids],
                             total: project_metrics[:total_issue_ids])].join(" · ")
  end

  # The thresholds of late of SPI, CPI and CR, for the performance chart
  # (assets/javascripts/evm_chart_controller.js draws their lines and band).
  #
  # @param [Hash] cfg_param params (limit_spi, limit_cpi, limit_cr)
  # @return [Hash] thresholds ({ "spi" => 0.9, ... }) and thresholdLabel (with
  #   the placeholders {names} and {value} for the script)
  def performance_chart_thresholds(cfg_param)
    { thresholds: %w[spi cpi cr].index_with { |name| cfg_param[:"limit_#{name}"] },
      thresholdLabel: l(:label_threshold_line, names: "{names}", value: "{value}") }
  end

  # The tabs of the trend and details, in order.
  TREND_TABS = %w[TAB-01 TAB-02 TAB-03 TAB-04].freeze

  # The radio button of a tab. It belongs to the form of the options (the
  # form attribute), so "Apply" sends the selected tab and the page opens
  # again on it.
  #
  # @param [String] id id of the tab (TREND_TABS)
  # @return [String] html
  def trend_tab_radio(id)
    radio_button_tag("tab", id, id == selected_trend_tab, id: id, class: "tab-switch", form: "query_form")
  end

  # @return [String] the tab of the request, or the first one
  def selected_trend_tab
    TREND_TABS.include?(params[:tab]) ? params[:tab] : TREND_TABS.first
  end

  # A number with its sign, without the decimal of a whole number: +40, -2.5, 0
  #
  # @param [Numeric] value number
  # @return [String] number with the sign
  def signed_number(value)
    number = (value.to_f % 1).zero? ? value.to_i : value.to_f
    number.positive? ? "+#{number}" : number.to_s
  end
end
