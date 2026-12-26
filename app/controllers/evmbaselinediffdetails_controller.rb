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
    baseline = Evmbaseline.find_by(id: params[:baseline_id], project_id: @project.id)
    return render_404 if baseline.nil?

    assign_differences(baseline.evmbaselineIssues)
    assign_list_values
  end

  private

  # The attributes of an issue (and of a baseline issue) that the comparison reads.
  PLAN_ATTRIBUTES = %i[start_date due_date estimated_hours].freeze
  private_constant :PLAN_ATTRIBUTES

  # Compare the issues of the project (include descendants) with the issues of the baseline.
  #
  # @param [ActiveRecord::Relation<EvmbaselineIssue>] baselines issues of the baseline.
  def assign_differences(baselines)
    # plan of each issue now: issue id => dates and hours
    actual_issue = evm_issues(@project).to_h { |issue| [issue.id, plan_of(issue)] }
    # plan of each issue in the baseline
    @baseline_issue = baselines.to_h { |baseline| [baseline.issue_id, plan_of(baseline)] }
    # get issue data
    @modify_issues = diff_modify_issues(actual_issue, @baseline_issue).sort_by(&:id)
    @new_issues = diff_new_issues(actual_issue, @baseline_issue).sort_by(&:id)
    @remove_issues = diff_remove_issues(actual_issue, @baseline_issue).sort_by(&:id)
  end

  # What the lists show of the issues: only the modified ones show "baseline -> now".
  def assign_list_values
    issues = @modify_issues + @new_issues + @remove_issues
    plans = @baseline_issue.slice(*@modify_issues.map(&:id))
    @list_values = EvmIssueListValues.new(issues, @cfg_param[:basis_date], baseline_plans: plans)
  end

  # The plan of an issue: what the comparison reads of it.
  #
  # @param [Issue, EvmbaselineIssue] record an issue, or the issue of a baseline
  # @return [Hash] start_date, due_date and estimated_hours
  def plan_of(record)
    PLAN_ATTRIBUTES.index_with { |attribute| record.public_send(attribute) }
  end
end
