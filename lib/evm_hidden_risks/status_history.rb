class EvmHiddenRisks
  # The status and the done ratio that issues had on a past date, from their journals: the value
  # before the first change after the date, or the value now when it has not changed since.
  module StatusHistory
    module_function

    # The status of each issue at the end of a date. One query. An issue created after the date
    # had not been started on it: its status is the default one of its tracker.
    #
    # @param [Array<Issue>] issues issues (with their trackers loaded)
    # @param [Date] date date
    # @return [Hash{Integer => Integer}] issue id => status id
    def statuses_on(issues, date)
      statuses = values_on(issues.to_h { |issue| [issue.id, issue.status_id] }, "status_id", date)
      created_after(issues, date).each { |issue| statuses[issue.id] = issue.tracker&.default_status_id }
      statuses
    end

    # The done ratio of each issue at the end of a date. One query. With the done ratio of the
    # statuses, Redmine records its changes in the journals too. An issue created after the date
    # had none done on it, as in the EV, which earns the ratio of the creation on the creation date.
    #
    # @param [Array<Issue>] issues issues
    # @param [Date] date date
    # @return [Hash{Integer => Integer}] issue id => done ratio
    def done_ratios_on(issues, date)
      ratios = values_on(issues.to_h { |issue| [issue.id, issue.done_ratio.to_i] }, "done_ratio", date)
      created_after(issues, date).each { |issue| ratios[issue.id] = 0 }
      ratios
    end

    # @param [Array<Issue>] issues issues
    # @param [Date] date date
    # @return [Array<Issue>] those created after the end of the date
    def created_after(issues, date)
      day_end = EvmDayEnd.of(date)
      issues.select { |issue| issue.created_on && issue.created_on > day_end }
    end

    # The values of an attribute at the end of a date.
    #
    # @param [Hash{Integer => Integer}] values issue id => value now. It is updated.
    # @param [String] attribute name of the attribute in the journals
    # @param [Date] date date
    # @return [Hash{Integer => Integer}] issue id => value on the date
    def values_on(values, attribute, date)
      changes_after(values.keys, attribute, date).each { |issue_id, old_value| values[issue_id] = old_value.to_i }
      values
    end

    # The first change of an attribute of each issue after a date.
    #
    # @param [Array<Integer>] issue_ids ids of the issues
    # @param [String] attribute name of the attribute in the journals
    # @param [Date] date date
    # @return [Hash{Integer => String}] issue id => the value before the change
    def changes_after(issue_ids, attribute, date)
      return {} if issue_ids.empty?

      rows = Journal.where(journalized_type: "Issue", journalized_id: issue_ids,
                           journal_details: { property: "attr", prop_key: attribute }).
               where("journals.created_on > ?", EvmDayEnd.of(date)).
               joins(:details).
               order("journals.created_on", "journals.id").
               pluck(Arel.sql("journals.journalized_id"), Arel.sql("journal_details.old_value"))
      rows.each_with_object({}) { |(issue_id, old_value), first| first[issue_id] ||= old_value }
    end
  end
end
