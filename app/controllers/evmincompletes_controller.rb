# Incomplete issues controller.
# This controller provides the page of the incomplete issues: the issues
# whose due date is on or before the basis date but that are not finished
# (it was a tab of the main page).
#
class EvmincompletesController < BaseevmController
  # menu
  menu_item :issuevm
  # Permission: view_evms (init.rb), same as the main EVM page
  before_action :authorize

  # index of the incomplete issues, the oldest due date first.
  #
  def index
    @basis_date = basis_date_or_today
    @cfg_param[:basis_date] = @basis_date
    @incomplete_issues = incomplete_project_issues(@project, @basis_date)
    @overdue_count = overdue_issue_count(@incomplete_issues, @basis_date)
    @back_param = back_param
  end

  private

  # The options of the main page to go back to: the basis date and the
  # baseline it was opened with.
  #
  # @return [Hash] basis_date and evmbaseline_id
  def back_param
    { basis_date: @basis_date,
      evmbaseline_id: params[:evmbaseline_id].presence || params[:baseline_id].presence }.compact
  end
end
