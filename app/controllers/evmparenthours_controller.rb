# Parent issues with estimated time controller.
# This controller provides the page of the issues that have children and
# estimated time of their own (the main page warns of them).
#
class EvmparenthoursController < BaseevmController
  # menu
  menu_item :issuevm
  # Permission: view_evms (init.rb), same as the main EVM page
  before_action :authorize

  # index of the parent issues that hold estimated time.
  #
  def index
    @cfg_param[:basis_date] = basis_date_or_today
    keep_view_baseline
    @parent_issues = parent_issues_with_hours(@project)
    @parent_hours = parent_hours_summary(@project)
    @list_values = EvmIssueListValues.new(@parent_issues, @cfg_param[:basis_date])
  end
end
