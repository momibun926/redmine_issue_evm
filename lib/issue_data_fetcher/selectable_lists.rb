module IssueDataFetcher
  # Lists the pages offer to select from (assignee, version, tracker, parent issue).
  # Mixed into IssueDataFetcher: the methods use its query helpers (evm_target_condition and others).
  module SelectableLists
    # Get assignee ids of the target issues of the project.
    #
    # @param [Project] proj project object
    # @return [Array<Integer, nil>] assigned_to_id (nil for no assignee)
    def assignee_ids(proj)
      project_issues(proj).
        where(evm_target_condition).
        distinct.
        pluck(:assigned_to_id)
    end

    # Selectable assignee list.
    #
    # @param [Project] proj project object
    # @return [Hash] assignee (see #assignee_name) => assigned_to_id
    def selectable_assignee_list(proj)
      assignee_ids(proj).index_by { |id| assignee_name(id) }
    end

    # Selectable version list.
    #
    # @param [Project] proj project object
    # @return [ActiveRecord::Relation<Issue>] fixed_version_id and versions.name of the versions of the target issues
    def selectable_version_list(proj)
      project_issues(proj).
        select(:fixed_version_id, "versions.name").
        where(evm_target_condition).
        joins(:fixed_version).
        group(:fixed_version_id, "versions.name")
    end

    # Selectable tracker list
    #
    # @param [Project] proj project object
    # @return [ActiveRecord::Relation<Issue>] tracker_id and trackers.name of the trackers of the target issues
    def selectable_tracker_list(proj)
      project_issues(proj).
        select(:tracker_id, "trackers.name").
        where(evm_target_condition).
        joins(:tracker).
        group(:tracker_id, "trackers.name")
    end

    # Selectable parent issue list: the top-level issues of the project (not
    # of its descendant projects) that have children.
    #
    # @param [Project] proj project object
    # @return [ActiveRecord::Relation<Issue>] parent issues (id and subject)
    def selectable_parent_issues_list(proj)
      Issue.where(project_id: proj.id).
        select(:id, :subject).
        where(parent_id: nil).
        where((Issue.arel_table[:rgt] - Issue.arel_table[:lft]).gt(1))
    end

    # user name
    # include nil. When userid is nil, no assigned name.
    #
    # @param [Integer, nil] id assignee id or user group id
    # @return [User, Group, String, nil] the user or the group (nil when neither exists), or the "no assignee" label
    def assignee_name(id)
      return l(:no_assignee) if id.blank?

      User.find_by(id: id) || Group.find_by(id: id)
    end
  end
end
