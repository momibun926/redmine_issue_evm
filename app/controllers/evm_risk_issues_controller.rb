# Base of the pages of the issues that the totals of SV and CV can hide
# (EvmHiddenRisks): the issues not started or not finished (SV) and the
# issues over their estimate (CV). The lists are made by EvmHiddenRisks, as
# the rows of the cards of the main page, so that the counts are the same.
#
# The issues are judged on the basis date, with the plan of the baseline (the
# one of the request, or the latest, as the main page does).
class EvmRiskIssuesController < BaseevmController
  # Permission: view_evms (init.rb), same as the main EVM page
  before_action :authorize, :find_view_baseline

  private

  # The issues of each group on the basis date (@hidden_risks), and the
  # options that the links of the page carry.
  def build_hidden_risks
    @basis_date = basis_date_or_today
    @cfg_param[:basis_date] = @basis_date
    @cfg_param[:baseline_id] = @baseline&.id
    rows = @baseline&.evmbaselineIssues.to_a
    issues = rows.empty? ? evm_issues(@project) : planned_issues(@project, rows.map(&:issue_id))
    @hidden_risks = EvmHiddenRisks.new(issues, rows, @basis_date)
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

    rows = @baseline.evmbaselineIssues.where(issue_id: issues.map(&:id))
    EvmBaselinePlans.shown(issues, rows.to_h { |row| [row.issue_id, EvmBaselinePlans.plan_of(row)] })
  end
end
