# What the EV calculation (CalculateEv) reads from the database: the journals of
# the done ratio of the issues, in one query. It is of use only in CalculateEv,
# whose instance variables @basis_date and @journals_by_issue (what was read, of
# which #journals_of hands a single issue its own part) it uses.
module EvIssueReader
  # A change of the done ratio of an issue, as #done_ratio_journals reads it:
  # the id of the journal (of use to the tests), when it was made, the new done
  # ratio and the one before it.
  DoneRatio = Struct.new(:id, :created_on, :ratio, :old_ratio)

  # The journals the EV calculation reads, in one query: the changes of the done
  # ratio of the issues until the basis date, and the first change of each issue
  # (it can be after the basis date), which tells the done ratio the issue was
  # created with. The statuses of the issues, which Issue#closed? reads, are
  # loaded in one query too.
  #
  # @param [Array<Issue>] issues target issues of EVM
  # @return [Hash{Integer => Array<DoneRatio>}] done ratio changes of each issue, oldest first
  def ev_journals_by_issue(issues)
    preload_statuses(issues)
    issue_journals_by_issue(issues.map(&:id))
  end

  # Journals that changed the done ratio of the issues, in one query.
  #
  # @param [Array<Integer>] issue_ids ids of the issues
  # @return [Hash{Integer => Array<DoneRatio>}] done ratio changes of each issue, oldest first
  def issue_journals_by_issue(issue_ids)
    return {} if issue_ids.empty?

    done_ratio_journals(issue_ids).group_by(&:first).
      transform_values { |rows| rows.map { |row| DoneRatio.new(*row.drop(1)) } }
  end

  private

  # Done ratio changes of an issue, from the journals read in one query
  # by CalculateEv#calculate_earned_value (see #ev_journals_by_issue).
  #
  # @param [Issue] issue target issue
  # @return [Array<DoneRatio>] done ratio changes, oldest first
  def journals_of(issue)
    @journals_by_issue.fetch(issue.id, [])
  end

  # Load the statuses of the issues in one query.
  #
  # @param [Array<Issue>] issues issues
  def preload_statuses(issues)
    ActiveRecord::Associations::Preloader.new(records: issues, associations: :status).call if issues.any?
  end

  # The changes until the basis date, and the first one of each issue.
  #
  # @param [ActiveRecord::Relation<Journal>] changes changes of the done ratio
  # @return [ActiveRecord::Relation<Journal>] the changes to read
  def until_basis_date_and_first(changes)
    first_ids = changes.group("journals.journalized_id").select("MIN(journals.id)")
    changes.where(journals: { created_on: ..EvmDayEnd.of(@basis_date) }).or(changes.where(journals: { id: first_ids }))
  end

  # The values themselves, not Journal and JournalDetail records: the EV
  # calculation reads nothing else of them, and a project has thousands of
  # these rows.
  #
  # @param [Array<Integer>] issue_ids ids of the issues
  # @return [Array<Array>] issue id, journal id, created_on, the new and the old done ratio of each row
  def done_ratio_journals(issue_ids)
    changes = Journal.where(journalized_type: "Issue", journalized_id: issue_ids,
                            journal_details: { prop_key: "done_ratio" }).joins(:details)
    until_basis_date_and_first(changes).
      order("journals.created_on", "journals.id").
      pluck(Arel.sql("journals.journalized_id"), Arel.sql("journals.id"),
            Arel.sql("journals.created_on"), Arel.sql("journal_details.value"),
            Arel.sql("journal_details.old_value"))
  end
end
