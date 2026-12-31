# Trackers EVM controller.
# This controller provides the "EVM broken down by tracker" view.
# See EvmBreakdownController for the shared index/create_evm_data logic.
#
class EvmtrackersController < EvmBreakdownController
  menu_item :issuevm

  private

  # (see EvmBreakdownController#breakdown_param)
  def breakdown_param
    :selected_tracker_id
  end

  # (see EvmBreakdownController#selectable_options)
  # @return [ActiveRecord::Relation<Issue>] tracker_id and trackers.name of the target issues
  def selectable_options
    selectable_tracker_list(@project, @baseline&.id)
  end

  # Only the trackers of the list may be selected.
  #
  # @return [Array<String>] ids of the trackers
  def offered_ids
    @selectable_options.map { |issue| issue.tracker_id.to_s }
  end

  # (see EvmBreakdownController#evm_inputs_for)
  # The description is the name of the tracker.
  def evm_inputs_for(id)
    condition = { tracker_id: id }
    description = Tracker.where(id: id).pluck(:name).join(" ")
    [*item_issues(condition), description]
  end
end
