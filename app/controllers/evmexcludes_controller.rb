# Exclude EVM controller.
# This controller provides the page of the issues the EVM is not calculated
# from (no start date, or no due date and no version with a due date).
#
class EvmexcludesController < BaseevmController
  # menu
  menu_item :issuevm
  # Permission: view_evms (init.rb), same as the main EVM page
  before_action :authorize
  # index for exclude issues EVM view.
  #
  def index
    # View options
    @cfg_param[:basis_date] = basis_date_or_today
    keep_view_baseline
    # with baselines, the page says that the issues of a baseline still count in EV and AC
    @has_baseline = Evmbaseline.latest_of(@project).present?
    @exclude_issues = excluded_issues(@project).order(:id).to_a
    @list_values = EvmIssueListValues.new(@exclude_issues, @cfg_param[:basis_date])
  end
end
