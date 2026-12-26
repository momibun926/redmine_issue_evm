# What the issue lists of a page show of each issue besides its own
# attributes: the EV and the spent time (AC) until the basis date, and the plan
# of the baseline where the list compares with it. Read for all the lists of the
# page at once.
class EvmIssueListValues
  # @return [Date] basis date of the EV and the AC
  attr_reader :basis_date

  # Constructor
  #
  # @param [Array<Issue>] issues the issues of all the lists of the page
  # @param [Date] basis_date basis date
  # @param [Hash{Integer => Hash}] baseline_plans issue id => plan in the baseline
  #   (start_date, due_date, estimated_hours); empty for no comparison
  # @param [User] user the user who looks at the page
  def initialize(issues, basis_date, baseline_plans: {}, user: User.current)
    @issues = issues.to_a
    @basis_date = basis_date
    @baseline_plans = baseline_plans
    @user = user
    preload_issues
    # a new CalculateEv without issues: only its reading of one issue at a time is used.
    # An issue with a plan in the baseline earns the hours of the plan, as in the EV of the pages.
    planned_hours = baseline_plans.transform_values { |plan| plan[:estimated_hours] }
    @earned = CalculateEv.new(basis_date, [], planned_hours).earned_value_by_issue(@issues)
    @spent = spent_hours_by_issue
  end

  # @param [Issue] issue issue of the lists
  # @return [Float] EV until the basis date, in hours
  def earned_value_of(issue)
    @earned.fetch(issue.id, 0.0).round(2)
  end

  # Spent time until the basis date, of all users.
  #
  # @param [Issue] issue issue of the lists
  # @return [Float, nil] hours; nil when the user may not view the spent time of the project of the issue
  def spent_hours_of(issue)
    return nil unless @user.allowed_to?(:view_time_entries, issue.project)

    @spent.fetch(issue.id, 0.0).to_f.round(2)
  end

  # The role of the user lets them view only their own spent time somewhere in
  # the lists, while the lists show the total of all users: the page says so.
  #
  # @return [Boolean]
  def spent_hours_beyond_own?
    @issues.map(&:project).uniq.any? do |project|
      @user.allowed_to?(:view_time_entries, project) && !views_all_time_entries?(project)
    end
  end

  # The plan in the baseline that the list compares an issue with.
  #
  # @param [Issue] issue issue of the lists
  # @return [Hash, nil] plan, nil for no comparison
  def baseline_plan_of(issue)
    @baseline_plans[issue.id]
  end

  private

  # @param [Project] project project
  # @return [Boolean] true when a role of the user in the project views the spent time of all users
  def views_all_time_entries?(project)
    @user.allowed_to?(:view_time_entries, project) do |role, _user|
      role.time_entries_visibility == "all"
    end
  end

  # Load what the lists show of the issues, once for all of them.
  def preload_issues
    return if @issues.empty?

    ActiveRecord::Associations::Preloader.new(records: @issues,
                                              associations: %i[project status assigned_to
                                                               fixed_version priority]).call
  end

  # @return [Hash{Integer => Float}] issue id => hours until the basis date, in one query
  def spent_hours_by_issue
    return {} if @issues.empty?

    TimeEntry.where(issue_id: @issues.map(&:id), spent_on: ..@basis_date).group(:issue_id).sum(:hours)
  end
end
