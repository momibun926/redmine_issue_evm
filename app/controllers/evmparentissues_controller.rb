# Parent issues controller.
# This controller provides the "EVM broken down by parent issue" view.
# See EvmBreakdownController for the shared index/create_evm_data logic.
#
class EvmparentissuesController < EvmBreakdownController
  menu_item :issuevm

  private

  # (see EvmBreakdownController#breakdown_param)
  def breakdown_param
    :selected_parent_issue_id
  end

  # (see EvmBreakdownController#selectable_options)
  # @return [ActiveRecord::Relation<Issue>] top-level issues of the project that have children
  def selectable_options
    selectable_parent_issues_list(@project)
  end

  # Only the parent issues of the list may be selected.
  #
  # @return [Array<String>] ids of the issues
  def offered_ids
    @selectable_options.map { |issue| issue.id.to_s }
  end

  # (see EvmBreakdownController#evm_inputs_for)
  # The issues are the parent issue and its descendants; the description is its subject.
  def evm_inputs_for(id)
    planned = planned_parent_issues(@project, id, baseline_issue_ids(@baseline.id)) if baseline_issues_by_id
    [parent_issues(@project, id), planned, Issue.find(id).subject]
  end
end
