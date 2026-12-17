# What the EV calculation (CalculateEv) reads from the database: the closed
# child of a parent issue, and the journals of the done ratio of the issues.
module EvIssueReader
  # The child (or grandchild, ...) of a parent issue that was closed last.
  #
  # @param [Issue] issue parent issue
  # @return [Issue] the descendant closed last (nil without descendants)
  def issue_child(issue)
    Issue.where(root_id: issue.root_id).
      where(Issue.arel_table[:lft].gt(issue.lft)).
      where(Issue.arel_table[:rgt].lt(issue.rgt)).
      order(closed_on: :DESC).first
  end

  # The journals the EV calculation reads, in one query: those of the closed
  # issues and of the issues with a done ratio. The statuses of the issues,
  # which Issue#closed? reads, are loaded in one query too.
  #
  # @param [Array<Issue>] issues target issues of EVM
  # @param [Date] basis_date basis date
  # @return [Hash{Integer => Array<Journal>}] journals of each issue, oldest first
  def ev_journals_by_issue(issues, basis_date)
    preload_statuses(issues)
    ids = issues.select { |issue| issue.closed? || issue.done_ratio.positive? }.map(&:id)
    issue_journals_by_issue(ids, basis_date)
  end

  # Journals that changed the done ratio of the issues, until the end of the
  # basis date, in one query.
  #
  # @param [Array<Integer>] issue_ids ids of the issues
  # @param [Date] basis_date basis date
  # @return [Hash{Integer => Array<Journal>}] journals of each issue, oldest first
  def issue_journals_by_issue(issue_ids, basis_date)
    return {} if issue_ids.empty?

    done_ratio_journals(issue_ids, basis_date).group_by(&:journalized_id)
  end

  private

  # Load the statuses of the issues in one query.
  #
  # @param [Array<Issue>] issues issues
  def preload_statuses(issues)
    ActiveRecord::Associations::Preloader.new(records: issues, associations: :status).call if issues.any?
  end

  def done_ratio_journals(issue_ids, basis_date)
    Journal.where(journalized_type: "Issue", journalized_id: issue_ids,
                  journal_details: { prop_key: "done_ratio" }).
      where(journals: { created_on: ..basis_date.end_of_day }).
      includes(:details).
      order("journals.created_on", "journals.id")
  end
end
