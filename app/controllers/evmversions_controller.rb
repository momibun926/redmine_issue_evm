# Version controller.
# This controller provides the "EVM broken down by version" view.
# See EvmBreakdownController for the shared index/create_evm_data logic.
#
class EvmversionsController < EvmBreakdownController
  menu_item :issuevm

  private

  # (see EvmBreakdownController#breakdown_param)
  def breakdown_param
    :selected_version_id
  end

  # (see EvmBreakdownController#selectable_options)
  # @return [ActiveRecord::Relation<Issue>] fixed_version_id and versions.name of the target issues
  def selectable_options
    selectable_version_list(@project)
  end

  # Only the versions of the target issues of the project may be selected.
  #
  # @return [Array<String>] ids of the versions
  def offered_ids
    @selectable_options.map { |issue| issue.fixed_version_id.to_s }
  end

  # The EVM of a version is calculated from the issues of the project in the
  # URL and its subprojects, like the other breakdowns. A version can belong
  # to another project (a subproject, or a project that shares it), but the
  # issues of the other projects that use it are not counted.
  # The description is the name of the project of the version and the name of the version.
  # (see EvmBreakdownController#evm_inputs_for)
  def evm_inputs_for(id)
    version = Version.find(id)
    condition = { fixed_version_id: id }
    description = "#{version.project.name} #{version.name}"
    [evm_issues(@project, condition), evm_costs(@project, planned_only(condition)), description]
  end
end
