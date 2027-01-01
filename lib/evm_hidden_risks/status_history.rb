class EvmHiddenRisks
  # The status that issues had on a past date, from their journals.
  module StatusHistory
    module_function

    # The status of each issue at the end of a date: the status before the first
    # change of the status after it, or the status now when it has not changed
    # since. One query.
    #
    # @param [Array<Issue>] issues issues
    # @param [Date] date date
    # @return [Hash{Integer => Integer}] issue id => status id
    def statuses_on(issues, date)
      statuses = issues.to_h { |issue| [issue.id, issue.status_id] }
      changes_after(statuses.keys, date).each { |issue_id, old_value| statuses[issue_id] = old_value.to_i }
      statuses
    end

    # The first change of the status of each issue after a date.
    #
    # @param [Array<Integer>] issue_ids ids of the issues
    # @param [Date] date date
    # @return [Hash{Integer => String}] issue id => the status before the change
    def changes_after(issue_ids, date)
      return {} if issue_ids.empty?

      rows = Journal.where(journalized_type: "Issue", journalized_id: issue_ids,
                           journal_details: { property: "attr", prop_key: "status_id" }).
               where("journals.created_on > ?", EvmDayEnd.of(date)).
               joins(:details).
               order("journals.created_on", "journals.id").
               pluck(Arel.sql("journals.journalized_id"), Arel.sql("journal_details.old_value"))
      rows.each_with_object({}) { |(issue_id, old_value), first| first[issue_id] ||= old_value }
    end
  end
end
