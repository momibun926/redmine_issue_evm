# Abstract base controller for the EVM "breakdown by X" pages: by assignee,
# by version, by tracker and by parent issue (EvmassigneesController,
# EvmversionsController, EvmtrackersController, EvmparentissuesController).
#
# The four pages share the same steps: read the selected id(s) from params,
# build the selectable list, fetch issues/costs for every selected id,
# calculate EVM and build chart data. Each subclass only implements the
# methods that differ. Not routed directly -- see config/routes.rb.
#
# `menu_item :issuevm` is declared in each subclass, not here: Redmine keeps
# it in a class-level instance variable, which subclasses do not inherit.
class EvmBreakdownController < BaseevmController
  # Permission: view_evms (init.rb), same as the main EVM page.
  # Unlike menu_item, before_action is inherited, so this covers all four
  # subclasses.
  before_action :authorize
  # The judgements of the values need the setting, as on the main page
  before_action :redirect_to_new_setting, if: -> { @evm_setting.blank? }
  before_action :find_view_baseline

  # View of the breakdown page.
  #
  # 1. set options of view request
  # 2. get selectable list
  # 3. calculate EVM of each selected id
  #
  def index
    # View options
    assign_view_options
    # selectable list
    @selectable_options = selectable_options
    # an id that the page does not offer is not found
    return render_404 unless selected_ids_offered?

    # calculate EVM (one per selected id)
    @evm_data = {}
    @evm_chart_data = {}
    create_evm_data if selected_ids.present?
  end

  private

  # Set the options of the view request to the cfg_param.
  def assign_view_options
    @cfg_param[:basis_date] = basis_date_or_today
    # The baseline of the calculation, as on the main page: the one of the request, or the latest
    @selectable_baseline = BaselineDataFetcher.selectable_baseline_list(@project)
    @cfg_param[:baseline_id] = @baseline&.id
    @cfg_param[breakdown_param] = params[breakdown_param]
    # The EVM chart of each selected id is shown only when asked (default off):
    # without it, the tables of the values are seen with little scrolling.
    @cfg_param[:display_chart] = params[:display_chart].present?
  end

  # ---- template methods: every subclass implements breakdown_param,
  # selectable_options, offered_ids and evm_inputs_for ----

  # @return [Symbol] the request/cfg_param key holding the selected id(s)
  def breakdown_param
    raise NotImplementedError, "#{self.class} must implement #breakdown_param"
  end

  # @return [Object] the selectable list for the view's <select>
  def selectable_options
    raise NotImplementedError, "#{self.class} must implement #selectable_options"
  end

  # The ids that the page offers for selection, as strings.
  #
  # @return [Array<String>] ids that may be selected
  def offered_ids
    raise NotImplementedError, "#{self.class} must implement #offered_ids"
  end

  # @param [String] id one selected id, as received from params
  # @return [Array(ActiveRecord::Relation<Issue>, ActiveRecord::Relation<Issue>, Object)] the target
  #   issues, the issues of the baseline (nil without one, see #item_issues) and EVM description
  #   (shown with to_s) for that id
  def evm_inputs_for(id)
    raise NotImplementedError, "#{self.class} must implement #evm_inputs_for"
  end

  # ---- shared implementation ----

  # @return [String, Array<String>, nil] the selected id(s) of the request
  def selected_ids
    @cfg_param[breakdown_param]
  end

  # Whether every selected id is one that the page offers (see #offered_ids). The id is looked up
  # with no other check of the project, so an id that the user may not see (an issue of another
  # project, a user) would otherwise show its name.
  def selected_ids_offered?
    offered = offered_ids
    Array(selected_ids).all? { |id| offered.include?(id.to_s) }
  end

  # The plan of the issues in the baseline of the page, read once for all the selected ids.
  #
  # @return [Hash{Integer => Array<EvmbaselineIssue>}, nil] issue id => its rows. nil without a
  #   baseline, or when the baseline has no issues at all (the issues now are the plan, as on the main page)
  def baseline_issues_by_id
    return @baseline_issues_by_id if defined?(@baseline_issues_by_id)

    @baseline_issues_by_id = @baseline&.evmbaselineIssues.to_a.group_by(&:issue_id).presence
  end

  # The issues of an item: the target issues, and with a baseline those of the baseline
  # (EV and AC count them, with or without dates now).
  #
  # @param [Hash] condition condition of the issues of the item
  # @return [Array(ActiveRecord::Relation<Issue>, ActiveRecord::Relation<Issue>)] target issues,
  #   and the issues of the baseline (nil without a baseline)
  def item_issues(condition)
    planned = planned_issues(@project, baseline_issue_ids(@baseline.id)).where(condition) if baseline_issues_by_id
    [evm_issues(@project, condition), planned]
  end

  # The plan of the issues of an item in the baseline.
  #
  # @param [Array<Issue>] issues issues of the item
  # @return [Array<EvmbaselineIssue>, nil] empty when the baseline plans none of them, nil without a baseline
  def baseline_plan_of(issues)
    plans = baseline_issues_by_id
    plans && issues.flat_map { |issue| plans.fetch(issue.id, []) }
  end

  # Create evm data
  #
  # 1. evm data: a baseline does not keep the assignee, the version and so on, so the issues are
  #    split by what they are now, and the baseline gives their plan. BAC, PV, EV and AC count the
  #    issues of the baseline only
  # 2. chart data (only when the chart is shown)
  #
  def create_evm_data
    Array(selected_ids).uniq.each do |id|
      issues, planned, description = evm_inputs_for(id)
      evm = item_evm(issues.to_a, planned&.to_a, planned || issues)
      evm.description = description
      @evm_data[id] = evm
      @evm_chart_data[id] = breakdown_chart_data(evm) if @cfg_param[:display_chart]
    end
  end

  # The EVM of an item.
  #
  # @param [Array<Issue>] issues target issues of the item
  # @param [Array<Issue>, nil] planned issues of the baseline of the item, nil without a baseline
  # @param [ActiveRecord::Relation<Issue>] spent issues whose spent time is the AC
  # @return [CalculateEvmLogic::CalculateEvm] EVM
  def item_evm(issues, planned, spent)
    CalculateEvmLogic::CalculateEvm.new(planned && baseline_plan_of(planned), issues, costs_of(spent),
                                        @cfg_param.merge(ev_issues: planned))
  end

  # The chart of an item. The hours of each day are the load of the assignee, so they
  # are those of the issues now, also with a baseline.
  #
  # @param [CalculateEvmLogic::CalculateEvm] evm EVM of the item
  # @return [Hash{Symbol => Array}] see ChartDataMaker.evm_chart_data
  def breakdown_chart_data(evm)
    ChartDataMaker.evm_chart_data(evm).merge(pv_daily: ChartDataMaker.pv_actual_daily_data(evm))
  end
end
