# What the EV calculation (CalculateEv) reads from the database: the journals of
# the done ratio of the issues, in one query. The private reader below hands a
# single issue its own part of what was read (it is of use only in CalculateEv,
# which sets the hash it reads).
module EvIssueReader
  # A change of the done ratio of an issue, as #done_ratio_journals reads it:
  # the id of the journal (of use to the tests), when it was made and the new
  # done ratio.
  DoneRatio = Struct.new(:id, :created_on, :ratio)

  # The journals the EV calculation reads, in one query: those of the closed
  # issues and of the issues with a done ratio. The statuses of the issues,
  # which Issue#closed? reads, are loaded in one query too.
  #
  # @param [Array<Issue>] issues target issues of EVM
  # @param [Date] basis_date basis date
  # @return [Hash{Integer => Array<DoneRatio>}] done ratio changes of each issue, oldest first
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
  # @return [Hash{Integer => Array<DoneRatio>}] done ratio changes of each issue, oldest first
  def issue_journals_by_issue(issue_ids, basis_date)
    return {} if issue_ids.empty?

    done_ratio_journals(issue_ids, basis_date).group_by(&:first).
      transform_values { |rows| rows.map { |row| DoneRatio.new(*row.drop(1)) } }
  end

  private

  # Done ratio changes of an issue, from the journals read in one query
  # by CalculateEv#calculate_earned_value (see #ev_journals_by_issue).
  #
  # @param [Issue] issue target issue
  # @param [Date] _basis_date basis date (the journals are read until then already)
  # @return [Array<DoneRatio>] done ratio changes, oldest first
  def journals_of(issue, _basis_date)
    @journals_by_issue.fetch(issue.id, [])
  end

  # Load the statuses of the issues in one query.
  #
  # @param [Array<Issue>] issues issues
  def preload_statuses(issues)
    ActiveRecord::Associations::Preloader.new(records: issues, associations: :status).call if issues.any?
  end

  # The values themselves, not Journal and JournalDetail records: the EV
  # calculation reads nothing else of them, and a project has thousands of
  # these rows.
  #
  # @param [Array<Integer>] issue_ids ids of the issues
  # @param [Date] basis_date basis date (the journals until the end of it are read)
  # @return [Array<Array>] issue id, journal id, created_on and the new done ratio of each row
  def done_ratio_journals(issue_ids, basis_date)
    Journal.where(journalized_type: "Issue", journalized_id: issue_ids,
                  journal_details: { prop_key: "done_ratio" }).
      where(journals: { created_on: ..basis_date.end_of_day }).
      joins(:details).
      order("journals.created_on", "journals.id").
      pluck(Arel.sql("journals.journalized_id"), Arel.sql("journals.id"),
            Arel.sql("journals.created_on"), Arel.sql("journal_details.value"))
  end
end
