# Base of the pages of the issues that the totals of SV and CV can hide
# (EvmHiddenRisks): the issues not started or not finished (SV) and the
# issues over their estimate (CV). The lists are made by EvmHiddenRisks, as
# the rows of the cards of the main page, so that the counts are the same.
#
# The issues are judged on the basis date, with the plan of the baseline (the
# one of the request, or the latest, as the main page does).
class EvmRiskIssuesController < BaseevmController
  # Permission: view_evms (init.rb), same as the main EVM page
  before_action :authorize, :find_risk_baseline

  private

  # The baseline of the request; the latest of the project when none is given.
  # A baseline of another project is not found.
  # The links from the EVM pages carry baseline_id (CommonHelper#evm_view_params);
  # evmbaseline_id, the name on the main page, is read too.
  def find_risk_baseline
    id = params[:baseline_id].presence || params[:evmbaseline_id].presence
    @baseline = id ? Evmbaseline.find_by(id: id, project_id: @project.id) : Evmbaseline.latest_of(@project)
    render_404 if id && @baseline.nil?
  end

  # The issues of each group on the basis date (@hidden_risks), and the
  # options that the links of the page carry.
  def build_hidden_risks
    @basis_date = basis_date_or_today
    @cfg_param[:basis_date] = @basis_date
    @cfg_param[:baseline_id] = @baseline&.id
    @hidden_risks = EvmHiddenRisks.new(evm_issues(@project), @baseline&.evmbaselineIssues, @basis_date)
    @back_param = { basis_date: @basis_date, evmbaseline_id: @baseline&.id }.compact
  end

  # The issues of groups, with what the list shows of them loaded at once.
  #
  # @param [Array<Symbol>] groups names of the groups of EvmHiddenRisks
  # @return [Hash{Symbol => Array<Issue>}] group name => issues
  def risk_issues(groups)
    lists = groups.index_with { |group| @hidden_risks.public_send(group).issues }
    issues = lists.values.flatten
    @list_values = EvmIssueListValues.new(issues, @basis_date, baseline_plans: baseline_plans_of(issues))
    lists
  end

  # The plan in the baseline of the issues of the lists, for "baseline -> now".
  #
  # @param [Array<Issue>] issues issues of the lists
  # @return [Hash{Integer => Hash}] issue id => plan, of the issues in the baseline
  def baseline_plans_of(issues)
    return {} if @baseline.nil?

    rows = @baseline.evmbaselineIssues.where(issue_id: issues.map(&:id)).index_by(&:issue_id)
    issues.select { |issue| rows.key?(issue.id) }.to_h { |issue| [issue.id, baseline_plan(rows[issue.id], issue)] }
  end

  # The plan of an issue in the baseline. The baseline holds the due date of the
  # version for an issue without one of its own: that is not a difference.
  #
  # @param [EvmbaselineIssue] row the issue in the baseline
  # @param [Issue] issue the issue now
  # @return [Hash] start_date, due_date and estimated_hours
  def baseline_plan(row, issue)
    of_version = issue.due_date.nil? && row.due_date == issue.fixed_version&.effective_date
    { start_date: row.start_date, due_date: (row.due_date unless of_version), estimated_hours: row.estimated_hours }
  end
end
