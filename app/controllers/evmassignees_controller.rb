# Assignee controller.
# This controller provides the "EVM broken down by assignee" view.
# See EvmBreakdownController for the shared index/create_evm_data logic.
#
class EvmassigneesController < EvmBreakdownController
  menu_item :issuevm

  private

  # (see EvmBreakdownController#breakdown_param)
  def breakdown_param
    :selected_assignee_id
  end

  # (see EvmBreakdownController#selectable_options)
  # @return [Hash] assignee => assigned_to_id (see IssueDataFetcher::SelectableLists#selectable_assignee_list)
  def selectable_options
    selectable_assignee_list(@project, @baseline&.id)
  end

  # Only the assignees of the list may be selected ("" is "no assignee").
  #
  # @return [Array<String>] ids of the users and the groups
  def offered_ids
    @selectable_options.values.map(&:to_s)
  end

  # (see EvmBreakdownController#evm_inputs_for)
  # The description is the assignee (User or Group), or the "no assignee" label.
  def evm_inputs_for(id)
    # search condition ("" / nil selection means "no assignee")
    condition = id.blank? ? { assigned_to_id: nil } : { assigned_to_id: id }
    [*item_issues(condition), assignee_name(id)]
  end
end
