# EVM controller.
# This controller provide main evm view.
#
# 1. before action (override)
# 2. selectable list for baseline
# 3. calculate EVM all projects include descendant
# 4. export to CSV
# 5. REST API (index.json / index.xml): EVM values of the project
#
class EvmsController < BaseevmController
  include EvmBaselineVariance
  include ProjectEvmBuilder

  # Values of the baseline option of the REST API.
  # latest: the latest baseline of the project, none: no baseline (the current issues)
  API_BASELINE_OPTIONS = %w[latest none].freeze
  # menu
  menu_item :issuevm
  # REST API (authenticated with the API key, as Redmine's own API)
  accept_api_auth :index
  # Before action (override)
  before_action :authorize
  # The options of the REST API must be valid
  before_action :check_api_options, only: :index, if: :api_request?
  # A baseline that is not of this project is not found
  before_action :find_selected_baseline, only: :index, unless: :api_request?

  # View of main page.
  # If the project has no EVM setting, go to the settings page.
  #
  # 1. set options of view request
  # 2. get selectable list(baseline)
  # 3. calculate EVM of project
  # 4. export CSV, or the EVM values (REST API)
  #
  def index
    # redirect evm setting
    return no_evm_setting if @evm_setting.blank?

    assign_view_options
    # calculate EVM (project)
    create_evm_data
    respond_to do |format|
      format.html { create_page_information }
      format.csv { send_evm_csv }
      format.api
    end
  end

  private

  # The project has no EVM setting: the setting page, or an error (REST API).
  #
  def no_evm_setting
    return render_api_errors(l(:error_api_no_evm_setting)) if api_request?

    redirect_to(new_project_evmsetting_path)
  end

  # Chart data, other information and the values for the report (the page only).
  #
  def create_page_information
    # create chart data
    @evm_chart_data = ChartDataMaker.evm_chart_data(@project_evm)
    # upper limit of the vertical axis, when the daily EAC goes over it (nil: automatic)
    @chart_y_max = ChartDataMaker.eac_daily_axis_max(@evm_chart_data)
    # create performance chart data
    @performance_chart_data = ChartDataMaker.performance_chart_data(@project_evm)
    # create other information
    create_other_information
    # the delays and overruns that the totals of SV and CV can hide
    @hidden_risks = hidden_risks
    # for create report
    create_report_param
  end

  # Check the options of the REST API: baseline and basis_date.
  #
  def check_api_options
    errors = []
    errors << l(:error_api_baseline_option) unless API_BASELINE_OPTIONS.include?(api_baseline_option)
    errors << l(:error_api_basis_date) if params[:basis_date].present? && requested_basis_date.nil?
    render_api_errors(errors) if errors.any?
  end

  # The baseline option of the REST API; latest when it is not given.
  #
  # @return [String] option value
  def api_baseline_option
    params[:baseline].presence || "latest"
  end

  # Set the options of the view request to the cfg_param,
  # and the selectable baseline (and the selected one).
  #
  def assign_view_options
    # Basis date of calculate
    @cfg_param[:basis_date] = basis_date_or_today
    # selectable baseline
    @selectable_baseline = BaselineDataFetcher.selectable_baseline_list(@project)
    @cfg_param[:baseline_id] = default_baseline_id
  end

  # Create the values handed to the report page (today's EVM values, in hours).
  #
  def create_report_param
    report_param = { status_date: @cfg_param[:basis_date], baseline_id: @cfg_param[:baseline_id] }
    @report_param = report_param.merge(today_evm_values)
  end

  # BAC and today's EVM values.
  #
  # @return [Hash] bac, pv, ev, ac, sv and cv
  def today_evm_values
    { bac: @project_evm.bac,
      pv: @project_evm.today_pv,
      ev: @project_evm.today_ev,
      ac: @project_evm.today_ac,
      sv: @project_evm.today_sv,
      cv: @project_evm.today_cv }
  end

  # Send the EVM as a CSV file.
  #
  def send_evm_csv
    send_data @project_evm.to_csv,
              type: "text/csv; header=present",
              filename: "evm_#{@project.name}_#{@cfg_param[:basis_date]}.csv"
  end

  # create EVM data
  #
  # The target issues and the issues of the baseline are read once here: the
  # calculation and the hidden risks (#hidden_risks) share them.
  #
  def create_evm_data
    @evm_issues = evm_issues(@project).to_a
    @baseline_issues = BaselineDataFetcher.project_baseline(@cfg_param[:baseline_id], @project)&.to_a
    # with a baseline, EV and AC are of its issues, with or without dates now
    @planned_issues = planned_issues(@project, @baseline_issues.map(&:issue_id)).to_a if @baseline_issues.present?
    # no data when the project has no eligible issues at all
    @no_data = @evm_issues.empty? && @planned_issues.blank?
    # calculate EVM (shared with EvmHookViewListener, see ProjectEvmBuilder)
    @project_evm = build_project_evm(@project, @cfg_param, issues: @evm_issues, baselines: @baseline_issues,
                                                           planned: @planned_issues)
  end

  # create other information data
  #
  def create_other_information
    # project metrics
    @project_metrics = project_metrics(@project, @project_evm)
    # count
    @breakdown_counts = breakdown_counts
    @exclude_count = @project_metrics[:total_issue_ids] - @project_metrics[:target_issue_ids]
    @parent_hours = parent_hours_summary(@project)
    # baseline difference
    @baseline_variance_amounts = baseline_variance_amounts(@project_evm, @cfg_param[:working_hours],
                                                           @cfg_param[:exclude_holiday], @cfg_param[:region])
  end

  # The delays and overruns that the totals of SV and CV can hide, for their
  # cards and the links to their pages.
  #
  # @return [EvmHiddenRisks] the issues of each group
  def hidden_risks
    EvmHiddenRisks.new(@planned_issues || @evm_issues, @baseline_issues, @cfg_param[:basis_date])
  end

  # Counts of the items that the breakdown pages offer, for their links.
  #
  # @return [Hash] controller => count
  def breakdown_counts
    baseline_id = @cfg_param[:baseline_id]
    { evmversions: selectable_version_list(@project, baseline_id).to_a.size,
      evmassignees: assignee_ids(@project, baseline_id).size,
      evmparentissues: selectable_parent_issues_list(@project).to_a.size,
      evmtrackers: selectable_tracker_list(@project, baseline_id).to_a.size }
  end

  # The baseline selected by the request must be one of the project (404 otherwise).
  # The parameter is compared as a whole: a list of ids is not one of them, even when one of its
  # ids is a baseline of the project.
  def find_selected_baseline
    return if params[:evmbaseline_id].blank?

    ids = Evmbaseline.newest_first(@project).ids.map(&:to_s)
    render_404 unless ids.include?(params[:evmbaseline_id])
  end

  # The baseline of the calculation: the selected one, or the latest. A
  # project that has baselines always uses one (there is no option to leave
  # them out); a project without baselines uses none.
  # REST API: the latest baseline, or none (see API_BASELINE_OPTIONS).
  #
  # @return [Integer, String, nil] id of the baseline (as the parameter gives it), nil for none
  def default_baseline_id
    return (api_baseline_option == "latest" ? @selectable_baseline.first&.id : nil) if api_request?

    params[:evmbaseline_id].presence || @selectable_baseline.first&.id
  end
end
