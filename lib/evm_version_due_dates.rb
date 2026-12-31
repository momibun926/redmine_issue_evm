# The due dates of the versions, for the issues without a due date of their own: such an
# issue is planned on the due date of its version.
module EvmVersionDueDates
  module_function

  # The due dates of the versions of the issues that have no due date of their own, in one query.
  #
  # @param [Array<Issue>] issues issues
  # @return [Hash{Integer => Date}] version id => due date (nil for a version without one)
  def of(issues)
    ids = issues.filter_map { |issue| issue.fixed_version_id if issue.due_date.nil? }.uniq
    ids.empty? ? {} : Version.where(id: ids).pluck(:id, :effective_date).to_h
  end
end
