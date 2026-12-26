# The charts of the pages: the markup and the data that the evm-chart Stimulus controller
# (assets/javascripts/evm_chart_controller.js) draws.
module EvmChartHelper
  # Series of the charts named with words (see #evm_chart_series_labels).
  EVM_CHART_WORD_SERIES = %i[pv_baseline eac_daily ac_forecast ev_forecast pv_daily].freeze

  # A chart drawn by the evm-chart Stimulus controller
  # (assets/javascripts/evm_chart_controller.js), the same way as the charts
  # of Redmine itself: the data is in a template, as JSON.
  #
  # @param [String] kind "project", "basic", "assignee" or "performance"
  # @param [Hash] data labels, series and the options of the kind of chart
  # @return [String] html
  def evm_chart_tag(kind, data)
    data = data.merge(seriesLabels: evm_chart_series_labels)
    tag.div(class: "evm-chart", data: evm_chart_controller_data(kind)) do
      tag.template(data.to_json, data: { evm_chart_target: "data" }) +
        tag.canvas(width: 900, height: 200, role: "img", "aria-label": evm_chart_text(kind, data),
                   data: { evm_chart_target: "canvas" })
    end
  end

  # The data attributes of the controller of a chart. It draws the chart again for the print.
  #
  # @param [String] kind kind of chart
  # @return [Hash] data attributes
  def evm_chart_controller_data(kind)
    { controller: "evm-chart", evm_chart_kind_value: kind,
      action: "beforeprint@window->evm-chart#beforePrint afterprint@window->evm-chart#afterPrint" }
  end

  # The alternative text of a chart (its values are in the tables of the pages): the name
  # of the chart, its period and the date of the vertical line.
  #
  # @param [String] kind kind of chart
  # @param [Hash] data data of the chart (see #evm_chart_tag)
  # @return [String] e.g. "EVM Charts, 01/05/2026 – 02/06/2026, Status date: 01/20/2026"
  def evm_chart_text(kind, data)
    title = l(kind == "performance" ? :subtitle_evm_chart_performance : :subtitle_evm_chart_main)
    basis_date = "#{data[:basisDateLabel]}: #{format_date(data[:basisDate].to_date)}" if data[:basisDate]
    [title, evm_chart_period(data[:labels]), basis_date].compact_blank.join(", ")
  end

  # @param [Array<String>, nil] labels dates of the chart ("YYYY-MM-DD")
  # @return [String] the first and the last date
  def evm_chart_period(labels)
    labels.to_a.values_at(0, -1).compact.map { |label| format_date(label.to_date) }.join(" – ")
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

  # Label of the basis date line on the charts
  #
  # @param [Date, nil] finished_date project finished date
  # @return [String] label name, "Basis date" or "Finished date"
  def basis_date_label(finished_date)
    finished_date.nil? ? l(:label_basis_date) : l(:label_finished_date)
  end
end
