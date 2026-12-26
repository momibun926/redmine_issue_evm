# Issue data fetcher
# This module is a function to collect ISSUE records necessary to calculate EVM
# It also collects a selectable list that is optionally specified
#
module IssueDataFetcher
  # The rest of the queries live in their own files (lib/issue_data_fetcher/).
  include SelectableLists
  include ProjectSummary
  include BaselineDiff

  # Condition of the issues the EVM is calculated from: an issue that has
  # a start date, and a due date or, when it has none, a version that has
  # a due date.
  #
  # @param [Arel::Table, Arel::Nodes::TableAlias] table the table of the issues
  #   (an alias for the ancestors of an issue, see #ancestor_join)
  # @return [Arel::Nodes::Grouping] condition
  def evm_target_condition(table = Issue.arel_table)
    started = table[:start_date].not_eq(nil)
    dated = started.and(table[:due_date].not_eq(nil))
    version_dated = started.and(table[:due_date].eq(nil)).
                      and(table[:fixed_version_id].in(Version.where.not(effective_date: nil).select(:id).arel))
    dated.or(version_dated)
  end

  # The issues above an issue in the tree (itself and its parents), joined as "ancestors".
  #
  # @return [Arel::Nodes::TableAlias] table of the ancestors
  def ancestor_table
    Issue.arel_table.alias("ancestors")
  end

  # Join of the issues to the issues above them in the tree (themselves and
  # their parents), which are named "ancestors" in the query.
  #
  # @return [Array<Arel::Nodes::Join>] join
  def ancestor_join
    issues = Issue.arel_table
    ancestors = ancestor_table
    issues.join(ancestors).
      on(ancestors[:root_id].eq(issues[:root_id]).
           and(ancestors[:lft].lteq(issues[:lft])).
           and(ancestors[:rgt].gteq(issues[:rgt]))).
      join_sources
  end

  # The issues of a project and of its descendant projects: what every query
  # of this module starts from.
  #
  # @param [Project] proj project
  # @return [ActiveRecord::Relation<Issue>] issues
  def project_issues(proj)
    Issue.cross_project_scope(proj, "descendants")
  end

  # Get issues of EVM for PV and EV.
  # Include descendants project. Only the issues of #evm_target_condition
  # (a start date, and a due date or a version with a due date).
  #
  # @param [Project] proj project object
  # @param [Hash, nil] condition fieldname(symbol) condition value, nil is no condition
  # @return [ActiveRecord::Relation<Issue>] issues
  def evm_issues(proj, condition = nil)
    project_issues(proj).
      where(evm_target_condition).
      where(condition)
  end

  # Get the issues of a parent issue: the issue itself and its descendants
  # that are targets (#evm_target_condition), when the parent issue is a target too.
  #
  # @param [Integer] issue_id selected issue
  # @return [ActiveRecord::Relation<Issue>] the issue and its descendants
  def parent_issues(issue_id)
    Issue.joins(ancestor_join).
      where(evm_target_condition).
      where(evm_target_condition(ancestor_table)).
      where(ancestors: { id: issue_id })
  end

  # Get spent time of project.
  # Include descendants project. Only the spent time of the issues of #evm_issues.
  #
  # @param [Project] proj project
  # @param [Hash, nil] condition fieldname(symbol) condition value, nil is no condition
  # @return [Hash{Date => Float}] spent_on => sum of hours
  def evm_costs(proj, condition = nil)
    project_issues(proj).
      where(evm_target_condition).
      where(condition).
      joins(:time_entries).
      group(:spent_on).sum(:hours)
  end

  # Get spent time of parent issue (of the issues of #parent_issues)
  #
  # @param [Integer] issue_id selected issue
  # @param [Hash, nil] condition fieldname(symbol) condition value, nil is no condition
  # @return [Hash{Date => Float}] spent_on => sum of hours
  def parent_issue_costs(issue_id, condition = nil)
    Issue.joins(ancestor_join).
      where(evm_target_condition).
      where(evm_target_condition(ancestor_table)).
      where(ancestors: { id: issue_id }).
      where(condition).
      joins(:time_entries).
      group(:spent_on).sum(:hours)
  end
end
