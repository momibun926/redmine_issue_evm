# Base controller.
# This controller provides common functions.
#
# 1. before actions
# 2. read common setting of this plugin
# 3. basis date and "Back" link of the request
#
class BaseevmController < ApplicationController
  include IssueDataFetcher
  include EvmSettingParamBuilder

  # BaselineDataFetcher, ChartDataMaker and CalculateEvmLogic are not
  # included here (see each file's own comment): the first two are called
  # explicitly (BaselineDataFetcher.foo(...), ChartDataMaker.foo(...)) and
  # the third is only ever referenced fully-qualified
  # (CalculateEvmLogic::CalculateEvm), so none of them need to be in this
  # controller's ancestor chain.

  # The basis dates that can be calculated with. A date far from today makes the
  # calculation and the charts go through every day between it and the plan.
  BASIS_DATE_RANGE = (Date.new(2000, 1, 1)..Date.new(2099, 12, 31))

  # Before action
  before_action :find_project, :find_common_setting

  helper_method :evm_back_url

  private

  # The page this page was opened from (the parameter back_url), for the
  # "Back" link. See EvmBackUrl.
  #
  # @return [String, nil] path, nil when it is not given or not a path of this Redmine
  def evm_back_url
    return @evm_back_url if defined?(@evm_back_url)

    @evm_back_url = EvmBackUrl.safe_path(params[:back_url], Redmine::Utils.relative_url_root)
  end

  # find common setting: the EVM setting of the project (@evm_setting) and
  # the options built from it (@cfg_param, empty without the setting).
  #
  def find_common_setting
    # check view setting
    @evm_setting = Evmsetting.find_by(project_id: @project.id)
    @cfg_param = {}
    return if @evm_setting.blank?

    @cfg_param = cfg_param_from_setting(@evm_setting)
  end

  # The project has no EVM setting: the page that makes it.
  def redirect_to_new_setting
    redirect_to new_project_evmsetting_path(@project)
  end

  # The main page that the chain of pages of this page began at (see EvmBackUrl.main_of).
  #
  # @return [String, nil] path, nil when the chain did not begin at the main page
  def evm_main_back_url
    EvmBackUrl.main_of(evm_back_url, Redmine::Utils.relative_url_root)
  end

  # The basis date of the request.
  #
  # @return [Date, nil] nil when it is not given, blank, not a date or out of BASIS_DATE_RANGE
  def requested_basis_date
    value = params[:basis_date]
    return unless value.is_a?(String)

    date = value.to_date
    date if BASIS_DATE_RANGE.cover?(date)
  rescue ArgumentError
    nil
  end

  # The basis date of the request; today when it is not usable.
  #
  # @return [Date] basis date
  def basis_date_or_today
    requested_basis_date || User.current.time_to_date(Time.current)
  end

  # The baseline of the request; the latest of the project when none is given.
  # A baseline of another project is not found. For the pages that show the plan of the main
  # page: the issues of the risks and the breakdowns.
  # The links from the EVM pages carry baseline_id (CommonHelper#evm_view_params);
  # evmbaseline_id, the name on the main page, is read too.
  def find_view_baseline
    id = params[:baseline_id].presence || params[:evmbaseline_id].presence
    @baseline = id ? project_baseline(id) : Evmbaseline.latest_of(@project)
    render_404 if id && @baseline.nil?
  end

  # A baseline of the project by an id of the request.
  #
  # @param [String, Integer, Object] id id; a list or a hash of a request is not one
  # @return [Evmbaseline, nil] nil when the project has no such baseline
  def project_baseline(id)
    Evmbaseline.find_by(id: id, project_id: @project.id) if id.is_a?(String) || id.is_a?(Integer)
  end

  # Keep the baseline of the request for the links of a page that does not use it, so that "Back"
  # goes to the main page with it. One that is not of this project is left out.
  def keep_view_baseline
    id = params[:baseline_id].presence || params[:evmbaseline_id].presence
    @cfg_param[:baseline_id] = project_baseline(id)&.id
  end

  # find project object (404 when it does not exist)
  #
  def find_project
    @project = Project.find(params.expect(:project_id))
  rescue ActiveRecord::RecordNotFound
    render_404
  end
end
