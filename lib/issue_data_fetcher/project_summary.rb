module IssueDataFetcher
  # Summary of the project shown on the main page: incomplete issues, project metrics and counts of the issues.
  # Mixed into IssueDataFetcher: the methods use its query helpers (evm_target_condition and others).
  module ProjectSummary
    # Get incomplete issues on basis date.
    #
    # @param [Project] proj project id
    # @param [Date] basis_date basis date
    # @return [Issue] issue object
    def incomplete_project_issues(proj, basis_date)
      project_issues(proj).
        where(evm_target_condition).
        where(incomplete_condition(basis_date)).
        where.not(done_ratio: 100).
        order(due_date: :ASC)
    end

    # Count of the overdue issues among incomplete issues: those due before the
    # basis date (an issue due on the basis date is not overdue yet).
    #
    # @param [Enumerable<Issue>] issues incomplete issues (see #incomplete_project_issues)
    # @param [Date] basis_date basis date
    # @return [Integer] count
    def overdue_issue_count(issues, basis_date)
      issues.count { |issue| issue.due_date < basis_date }
    end

    # project metrics
    # collect basic information of project.
    #
    # @param [Project] proj project object
    # @param [calculateEVM] evm calculate EVN class instance
    # @return [Hash] project metrics
    def project_metrics(proj, evm)
      issue_amount_metrics(proj).merge(plan_metrics(evm))
    end

    # Count of the issues of the project (include descendants).
    #
    # @param [Project] proj project object
    # @return [Integer] count
    def total_issue_count(proj)
      project_issues(proj).count
    end

    # Count of the issues the EVM is calculated from (see #evm_target_condition).
    #
    # @param [Project] proj project object
    # @return [Integer] count
    def target_issue_count(proj)
      project_issues(proj).where(evm_target_condition).count
    end

    # The issues of the project that the EVM is not calculated from.
    # Not "where.not(evm_target_condition)": the condition is NULL (not false) for an
    # issue that has a start date, no due date and no version, and NOT NULL is not true,
    # so that issue would be missing. The ids of the targets are left out instead.
    #
    # @param [Project] proj project object
    # @return [ActiveRecord::Relation<Issue>] issues
    def excluded_issues(proj)
      issues = project_issues(proj)
      issues.where.not(id: issues.where(evm_target_condition).select(:id))
    end

    # Count of the excluded issues, for the link to them.
    #
    # @param [Project] proj project object
    # @return [Integer] count
    def exclude_issue_count(proj)
      excluded_issues(proj).count
    end

    # The issues of the project that have children and estimated time of their own.
    # A parent issue is a heading for its children, which carry the work, so such an
    # issue is most likely a work that became a parent when a child was added to it.
    # The estimated time of a parent is counted (BAC, PV) as it is, the page warns of it.
    #
    # @param [Project] proj project object
    # @return [ActiveRecord::Relation<Issue>] issues, the oldest first
    def parent_issues_with_hours(proj)
      issues = Issue.arel_table
      project_issues(proj).
        where(issues[:rgt].gt(issues[:lft] + 1)).
        where(issues[:estimated_hours].gt(0)).
        order(:id)
    end

    # Count and total estimated hours of the issues of #parent_issues_with_hours, for the
    # warning of the main page.
    #
    # @param [Project] proj project object
    # @return [Hash] count (Integer) and hours (Float)
    def parent_hours_summary(proj)
      issues = parent_issues_with_hours(proj)
      { count: issues.count, hours: issues.sum(:estimated_hours).to_f }
    end

    # amount of issue in version
    #
    # @param [Project] proj project object
    # @return [Hash] amount of issues. each versions.
    def count_version_list(proj)
      project_issues(proj).
        where(evm_target_condition).
        joins(:fixed_version).
        group("versions.name").count
    end

    # amount of issue in assignee
    #
    # @param [Project] proj project object
    # @return [Hash] count of issues. each assignees (include noassign).
    def count_assignee_list(proj)
      project_issues(proj).
        where(evm_target_condition).
        group(:assigned_to_id).count.
        transform_keys { |id| assignee_name(id) }
    end

    # amount of issue in tracker
    #
    # @param [Project] proj project object
    # @return [Hash] count of issues. each trackers.
    def count_tracker_list(proj)
      project_issues(proj).
        where(evm_target_condition).
        joins(:tracker).
        group("trackers.name").count
    end

    private

    # Condition of the issues that are due by the basis date and were not
    # finished at the end of the day: the issues with an open status, and the
    # closed ones that were closed after the basis date. A closed issue
    # without closed_on (its status was made a closed one afterwards, or it
    # was imported) is finished.
    #
    # @param [Date] basis_date basis date
    # @return [Arel::Nodes::And] condition
    def incomplete_condition(basis_date)
      issues = Issue.arel_table
      closed_statuses = IssueStatus.where(is_closed: true).select(:id).arel
      open_status = issues[:status_id].not_in(closed_statuses)
      closed_after = issues[:closed_on].gt(basis_date.end_of_day)
      issues[:due_date].lteq(basis_date).and(open_status.or(closed_after))
    end

    # Amount of the issues of the project.
    #
    # @param [Project] proj project object
    # @return [Hash] total_issue_ids and target_issue_ids
    def issue_amount_metrics(proj)
      {
        # amount of total issue ids
        total_issue_ids: total_issue_count(proj),
        # amount of target issue ids
        target_issue_ids: target_issue_count(proj)
      }
    end

    # Plan, actual start date and state of the project.
    #
    # @param [calculateEVM] evm calculate EVN class instance
    # @return [Hash] plan start date, plan due date, actual start date, state and rest days to due date
    def plan_metrics(evm)
      {
        plan_start_date: evm.pv.start_date,
        plan_due_date: evm.pv.due_date,
        actual_start_date: [evm.ac.min_date, evm.ev.min_date].min,
        state: evm.project_state,
        # Rest days to due date
        due_date_difference: evm.pv.rest_days
      }
    end
  end
end
