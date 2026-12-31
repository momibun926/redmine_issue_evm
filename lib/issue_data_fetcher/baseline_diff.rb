module IssueDataFetcher
  # Issues that differ between the current plan and a baseline.
  # Mixed into IssueDataFetcher: the methods use its query helpers (evm_target_condition and others).
  module BaselineDiff
    # new issues: issues that are not in the baseline.
    #
    # @param [Hash{Integer => Hash}] actual_issue issue id => plan (start date, due date, estimated hours) now.
    # @param [Hash{Integer => Hash}] baseline_issue issue id => plan in the baseline.
    # @return [Array<Issue>] new issues.
    def diff_new_issues(actual_issue, baseline_issue)
      ids = actual_issue.keys - baseline_issue.keys
      Issue.find(ids)
    end

    # removed issues: issues of the baseline that are no longer target issues.
    # They can have been moved to any project, so only those that the current
    # user can see are returned.
    #
    # @param [Hash{Integer => Hash}] actual_issue issue id => plan (start date, due date, estimated hours) now.
    # @param [Hash{Integer => Hash}] baseline_issue issue id => plan in the baseline.
    # @return [Array<Issue>] remove issue issues. An issue that has been deleted
    #   from Redmine is not included, since there is nothing left to show.
    def diff_remove_issues(actual_issue, baseline_issue)
      ids = baseline_issue.keys - actual_issue.keys
      Issue.visible.where(id: ids).index_by(&:id).values_at(*ids).compact
    end

    # modified issues: issues in both whose plan differs from the baseline.
    #
    # @param [Hash{Integer => Hash}] actual_issue issue id => plan (start date, due date, estimated hours) now.
    # @param [Hash{Integer => Hash}] baseline_issue issue id => plan in the baseline.
    # @return [Array<Issue>] modified issues.
    def diff_modify_issues(actual_issue, baseline_issue)
      ids = (actual_issue.keys & baseline_issue.keys).reject { |id| actual_issue[id] == baseline_issue[id] }
      Issue.find(ids)
    end
  end
end
