# common helper.
# The helpers shared by the pages of the plugin: each helper of a page includes it.
#
module CommonHelper
  include EvmBreakdownHelper
  include EvmCardHelper
  include EvmIssueListHelper

  # Series of the charts named with words (see #evm_chart_series_labels).
  EVM_CHART_WORD_SERIES = %i[pv_baseline eac_daily ac_forecast ev_forecast pv_daily].freeze

  # The breakdown pages: controller => [label, icon, sprite of the plugin?]
  BREAKDOWN_NAV = { evmversions: [:label_nav_version, "package", nil],
                    evmassignees: [:label_nav_assignee, "user", nil],
                    evmparentissues: [:label_nav_parent_issue, "evm-parent-issue", "redmine_issue_evm"],
                    evmtrackers: [:label_nav_tracker, "evm-tracker", "redmine_issue_evm"] }.freeze

  # The pages to look into the cause of a delay, which the links at the top right
  # of each of them switch between: the breakdown pages, the issues not started
  # or not finished, and the issues over their estimate.
  INVESTIGATION_NAV = BREAKDOWN_NAV.merge(
    evmincompletes: [:label_nav_incomplete, "evm-incomplete", "redmine_issue_evm"],
    evmoverruns: [:label_nav_overrun, "evm-overrun", "redmine_issue_evm"]
  ).freeze

  # The options of the main page that a link to another EVM page carries: the
  # basis date and the baseline, not the whole cfg_param (the setting).
  #
  # @param [Hash, nil] cfg_param params
  # @return [Hash] basis_date and baseline_id, those that are set
  def evm_view_params(cfg_param)
    cfg_param ||= {}
    { basis_date: cfg_param[:basis_date], baseline_id: cfg_param[:baseline_id] }.compact_blank
  end

  # The path of the main page, with the basis date and the baseline of the page
  # it is linked from (the main page reads the baseline as evmbaseline_id).
  #
  # @param [Project] project project
  # @param [Hash, nil] cfg_param params
  # @return [String] path
  def evm_main_page_path(project, cfg_param)
    view = evm_view_params(cfg_param)
    project_evms_path(project, { basis_date: view[:basis_date], evmbaseline_id: view[:baseline_id] }.compact)
  end

  # What a link from one of the pages that are switched between carries to the
  # next: the basis date and the baseline (as on the page now, also when it was
  # changed there) and the page the chain was opened from (back_url), so that
  # "Back" goes to it from whichever page of the chain.
  #
  # @param [Hash, nil] cfg_param params
  # @return [Hash] basis_date, baseline_id and back_url, those that are set
  def evm_switch_params(cfg_param)
    back = (evm_back_url if respond_to?(:evm_back_url))
    evm_view_params(cfg_param).merge({ back_url: back }.compact)
  end

  # What a link to another page carries so that "Back" there comes back here:
  # this page (back_url).
  #
  # @return [Hash] back_url
  def evm_here_params
    { back_url: request.original_fullpath }
  end

  # What a link from the main page to a page that shows the same plan carries:
  # the basis date and the baseline, and this page (back_url).
  #
  # @param [Hash, nil] cfg_param params
  # @return [Hash] basis_date, baseline_id and back_url
  def evm_params_from_here(cfg_param)
    evm_view_params(cfg_param).merge(evm_here_params)
  end

  # The path of the fixed link to the main page (at the top right of the sub
  # pages): the main page the page was opened from, as it was (a basis date
  # changed on the page does not go with it); the main page with the options
  # of this page when it was not opened from it.
  #
  # @param [Project] project project
  # @param [Hash, nil] cfg_param params
  # @return [String] path
  def evm_main_link_path(project, cfg_param)
    back = (evm_back_url if respond_to?(:evm_back_url))
    from_main = back && EvmBackUrl.screen_name_key(back, Redmine::Utils.relative_url_root) == :label_nav_main
    from_main ? back : evm_main_page_path(project, cfg_param)
  end

  # A row of the options, as the options of Redmine's issue list: the label at
  # the left (div.field), the field at the right.
  #
  # @param [String] label the label (a label tag, or a text for a group of check boxes)
  # @return [String] html
  def evm_option_row(label, &)
    field = tag.div(capture(&))
    tag.div(tag.div(label, class: "field") + field)
  end

  # The "Back" link at the end of a page (an icon and the text). It goes to the
  # page this page was opened from (back_url) when there is one, otherwise to
  # the path the page gives. It is named after the page it goes to ("Back to Main").
  #
  # @param [String] path where it goes, without back_url
  # @return [String] html
  def evm_back_link(path)
    target = (evm_back_url if respond_to?(:evm_back_url)) || path
    link_to(sprite_icon("arrow-narrow-left", evm_back_label(target)), target, class: "icon icon-arrow-narrow-left")
  end

  # The text of a "Back" link: "Back to Main" and so on, or "Back" for a page
  # that has no name here.
  #
  # @param [String] target path the link goes to
  # @return [String] text
  def evm_back_label(target)
    key = EvmBackUrl.screen_name_key(target, Redmine::Utils.relative_url_root)
    key ? l(:label_back_to, name: l(key)) : l(:button_back)
  end

  # The title of the page (in the tab of the browser): the page, the title of
  # the plugin, then the project and Redmine (added by Redmine).
  #
  # @param [Symbol, nil] page locale key of the page; nil for the main page
  # @return [void]
  def evm_html_title(page = nil)
    html_title(*[page && l(page), l(:title_evm_tab)].compact)
  end

  # create no data area: the "no data" message when there is nothing to show.
  #
  # @param [Object] no_data what the page shows (issues, the selected ids, ...): the message is shown when it is blank
  # @return [String, nil] html, nil when it is not blank
  def display_no_data(no_data)
    tag.p(l(:label_no_data), class: "nodata") if no_data.blank?
  end

  # A chart drawn by the evm-chart Stimulus controller
  # (assets/javascripts/evm_chart_controller.js), the same way as the charts
  # of Redmine itself: the data is in a template, as JSON.
  #
  # @param [String] kind "project", "basic", "assignee" or "performance"
  # @param [Hash] data labels, series and the options of the kind of chart
  # @return [String] html
  def evm_chart_tag(kind, data)
    data = data.merge(seriesLabels: evm_chart_series_labels)
    tag.div(class: "evm-chart", data: { controller: "evm-chart", evm_chart_kind_value: kind }) do
      tag.template(data.to_json, data: { evm_chart_target: "data" }) +
        tag.canvas(width: 900, height: 200, data: { evm_chart_target: "canvas" })
    end
  end

  # Names of the series in the legend of the charts that are words, not
  # abbreviations (PV, EV, AC, BAC, EAC, SPI, CPI and CR stay as they are).
  #
  # @return [Hash] key of the series => name
  def evm_chart_series_labels
    EVM_CHART_WORD_SERIES.index_with { |key| l(:"label_chart_#{key}") }
  end

  # Data of a chart of EVM values (see #evm_chart_tag).
  #
  # @param [Hash] chart_data labels and series (see ChartDataMaker.evm_chart_data)
  # @param [Date] basis_date date of the vertical line: the finished date, or the basis date
  # @param [Date, nil] finished_date finished date of the project, if finished
  # @return [Hash] data
  def evm_chart_data(chart_data, basis_date, finished_date)
    { labels: chart_data[:labels], series: chart_data.except(:labels),
      basisDate: (finished_date || basis_date).to_date.iso8601, basisDateLabel: basis_date_label(finished_date) }
  end

  # A cell of a forecast value: "-" when the project is finished (it has no forecast)
  # or when the value cannot be calculated.
  #
  # @param [Date, nil] finished_date finished date of project
  # @param [Numeric, nil] evm_value EVM value
  # @return [String] html
  def forecast_value_finished(finished_date, evm_value)
    value = finished_date.nil? ? evm_value : nil
    tag.td(value || "-")
  end

  # Label of the basis date line on the charts
  #
  # @param [Date, nil] finished_date project finished date
  # @return [String] label name, "Basis date" or "Finished date"
  def basis_date_label(finished_date)
    finished_date.nil? ? l(:label_basis_date) : l(:label_finished_date)
  end

  # Unit of the ES values, shown below the ES table
  #
  # @param [Hash] cfg_param params
  # @return [String] html
  def explanation_es_unit(cfg_param)
    value = "#{l(:explanation_es_unit)} "
    value << "(#{l(:label_exclude_holidays)})" if cfg_param[:exclude_holiday]
    tag.p(value)
  end

  # start date difference from the baseline
  #
  # @param [Date] actual_date actual date
  # @param [Hash, nil] option_value plan of the issue in the baseline (start_date, ...); nil for no comparison
  # @return [String] html
  def diff_start_date(actual_date, option_value = nil)
    option_value.nil? ? format_date(actual_date) : diff_date(option_value[:start_date], actual_date)
  end

  # due date difference from the baseline
  #
  # @param [Date] actual_date actual date
  # @param [Hash, nil] option_value plan of the issue in the baseline (due_date, ...); nil for no comparison
  # @return [String] html
  def diff_due_date(actual_date, option_value = nil)
    option_value.nil? ? format_date(actual_date) : diff_date(option_value[:due_date], actual_date)
  end

  # date difference from the baseline: the date when they are the same,
  # "baseline -> actual" otherwise (as #diff_estimate_hours).
  #
  # @param [Date, nil] baseline_date date in the baseline (shown before the arrow)
  # @param [Date, nil] actual_date actual date (shown after the arrow)
  # @return [String] html
  def diff_date(baseline_date, actual_date)
    if baseline_date == actual_date
      format_date(actual_date)
    else
      tag.div("#{format_date(baseline_date)} -> #{format_date(actual_date)}", class: "baseline_diff")
    end
  end

  # estimate hours difference from the baseline: "baseline -> actual" when they differ.
  #
  # @param [Numeric] actual_hours actual hours
  # @param [Hash, nil] option_value plan of the issue in the baseline (estimated_hours, ...); nil for no comparison
  # @return [String] html
  def diff_estimate_hours(actual_hours, option_value = nil)
    return actual_hours if option_value.nil?

    if option_value[:estimated_hours] == actual_hours
      actual_hours
    else
      tag.div("#{option_value[:estimated_hours]} -> #{actual_hours}", class: "baseline_diff")
    end
  end
end
