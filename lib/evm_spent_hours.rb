# The spent time of issues until the basis date, of all users.
module EvmSpentHours
  module_function

  # Spent time of each issue until the basis date, in one query.
  #
  # @param [Array<Integer>] issue_ids ids of the issues
  # @param [Date] basis_date basis date (its spent time is counted)
  # @return [Hash{Integer => Float}] issue id => hours (an issue without spent time is not in it)
  def by_issue(issue_ids, basis_date)
    return {} if issue_ids.empty?

    TimeEntry.where(issue_id: issue_ids, spent_on: ..basis_date).group(:issue_id).sum(:hours)
  end
end
