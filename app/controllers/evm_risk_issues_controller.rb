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
    if issues.any?
      ActiveRecord::Associations::Preloader.new(records: issues,
                                                associations: %i[project assigned_to fixed_version priority]).call
    end
    lists
  end
end
