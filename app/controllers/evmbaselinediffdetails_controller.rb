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

  # The attributes of an issue (and of a baseline issue) that the comparison reads.
  PLAN_ATTRIBUTES = %i[start_date due_date estimated_hours].freeze
  private_constant :PLAN_ATTRIBUTES

  # Compare the issues of the project (include descendants) with the issues of the baseline.
  # An issue without a due date of its own is planned on the due date of its
  # version, which is also what the baseline holds for it.
  #
  # @param [ActiveRecord::Relation<EvmbaselineIssue>] baselines issues of the baseline.
  def assign_differences(baselines)
    # plan of each issue now: issue id => dates and hours
    actual_issue = actual_plans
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
    plans = @modify_issues.to_h { |issue| [issue.id, shown_plan(issue)] }
    @list_values = EvmIssueListValues.new(issues, @cfg_param[:basis_date], baseline_plans: plans)
  end

  # The plan of each issue of the project now. Keeps the date of the version of
  # the issues without a due date of their own (@version_due_dates).
  #
  # @return [Hash{Integer => Hash}] issue id => plan
  def actual_plans
    issues = evm_issues(@project).preload(:fixed_version).to_a
    @version_due_dates = issues.reject(&:due_date).to_h { |issue| [issue.id, issue.fixed_version&.effective_date] }
    issues.to_h do |issue|
      [issue.id, plan_of(issue).merge(due_date: issue.due_date || @version_due_dates[issue.id])]
    end
  end

  # The plan in the baseline, as the list of the modified issues shows it next to
  # the issue. The column of the due date holds the own date of the issue: for an
  # issue without one, the date of the version is shown only when it has changed.
  #
  # @param [Issue] issue a modified issue
  # @return [Hash] start_date, due_date and estimated_hours of the baseline, and
  #   version_due_date when the date of the version is to be shown
  def shown_plan(issue)
    plan = @baseline_issue[issue.id]
    return plan unless @version_due_dates.key?(issue.id)

    version_due_date = @version_due_dates[issue.id]
    return plan.merge(due_date: nil) if plan[:due_date] == version_due_date

    plan.merge(version_due_date: version_due_date)
  end

  # The plan of an issue: what the comparison reads of it.
  #
  # @param [Issue, EvmbaselineIssue] record an issue, or the issue of a baseline
  # @return [Hash] start_date, due_date and estimated_hours
  def plan_of(record)
    PLAN_ATTRIBUTES.index_with { |attribute| record.public_send(attribute) }
  end
end
