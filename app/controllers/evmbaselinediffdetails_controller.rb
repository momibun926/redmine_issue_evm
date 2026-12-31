# Baseline difference detail controller.
# This controller provides the page of the issues whose plan differs from
# the baseline: the new, modified and removed issues.
#
class EvmbaselinediffdetailsController < BaseevmController
  # menu
  menu_item :issuevm
  # Permission: view_evms (init.rb), same as the main EVM page
  before_action :authorize
  # display baseline difference detail
  #
  def index
    # basis date and baseline (Back goes to the main page with them)
    @cfg_param[:basis_date] = basis_date_or_today
    @cfg_param[:baseline_id] = params[:baseline_id]
    # A baseline of this project only: not found when it is missing, unknown or of another project
    @baseline = Evmbaseline.find_by(id: params[:baseline_id], project_id: @project.id)
    return render_404 if @baseline.nil?

    assign_differences(@baseline.evmbaselineIssues)
    assign_list_values
  end

  private

  # Compare the issues of the project (include descendants) with the issues of the baseline.
  # An issue without a due date of its own is planned on the due date of its
  # version, which is also what the baseline holds for it.
  #
  # @param [ActiveRecord::Relation<EvmbaselineIssue>] baselines issues of the baseline.
  def assign_differences(baselines)
    # plan of each issue now: issue id => dates and hours
    actual_issue = actual_plans(baselines.map(&:issue_id))
    # plan of each issue in the baseline
    @baseline_issue = baselines.to_h { |baseline| [baseline.issue_id, EvmBaselinePlans.plan_of(baseline)] }
    # get issue data
    @modify_issues = diff_modify_issues(actual_issue, @baseline_issue).sort_by(&:id)
    @new_issues = diff_new_issues(actual_issue, @baseline_issue).sort_by(&:id)
    @remove_issues = diff_remove_issues(actual_issue, @baseline_issue).sort_by(&:id)
  end

  # What the lists show of the issues: only the modified ones show "baseline -> now".
  def assign_list_values
    issues = @modify_issues + @new_issues + @remove_issues
    plans = EvmBaselinePlans.shown(@modify_issues, @baseline_issue)
    @list_values = EvmIssueListValues.new(issues, @cfg_param[:basis_date], baseline_plans: plans)
  end

  # The plan of each issue of the project now, on the due date of its version when it has none:
  # the target issues, and the issues of the baseline without the dates of a plan now (they are
  # modified, not removed, and are still counted in EV and AC).
  #
  # @param [Array<Integer>] baseline_ids ids of the issues of the baseline
  # @return [Hash{Integer => Hash}] issue id => plan
  def actual_plans(baseline_ids)
    issues = evm_issues(@project).to_a | planned_issues(@project, baseline_ids).to_a
    version_dates = EvmVersionDueDates.of(issues)
    issues.to_h do |issue|
      due_date = issue.due_date || version_dates[issue.fixed_version_id]
      [issue.id, EvmBaselinePlans.plan_of(issue).merge(due_date: due_date)]
    end
  end
end
