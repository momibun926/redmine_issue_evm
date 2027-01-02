require File.expand_path("../without_mails", __dir__)

module EvmUserope
  # Makes the project anew: 100 issues to work on and 5 parents.
  #
  # * Every issue takes two days (weekends and holidays are not left out) and is
  #   estimated at 16 hours. The dates are within a week before and after the day.
  # * 50 issues belong to 5 versions (10 each), 25 are the children of 5 parents
  #   (5 each) and 25 have neither. Each version and each parent has a period of
  #   its own.
  # * 3 assignees and 5 trackers, in turn.
  # * The issues that start in the first six days are closed on their due date,
  #   with the hours spent on that day. No done ratio is set.
  #
  # No random numbers: the data of a day is always the same.
  class Seeder
    # Days before and after the day the issues are within
    RANGE_DAYS = 7
    # The issues that start in this many days from the first day are closed
    CLOSED_DAYS = 6
    # Days of an issue
    ISSUE_DAYS = 2
    # Estimated hours of an issue
    ISSUE_HOURS = 16.0
    # Versions, and the issues of each
    VERSION_COUNT = 5
    ISSUES_PER_VERSION = 10
    # Parents, and the children of each
    PARENT_COUNT = 5
    CHILDREN_PER_PARENT = 5
    # Issues without a version and a parent
    SINGLE_COUNT = 25
    # Assignees and trackers
    ASSIGNEE_COUNT = 3
    TRACKER_COUNT = 5

    # @param [Date, nil] today day the dates are around (nil: today of the administrator)
    def initialize(today: nil)
      @today = today
      @sequence = 0
    end

    # Delete the project of the last run and make it again.
    #
    # @return [Project] project
    def run
      @admin = User.active.where(admin: true).order(:id).first || raise("There is no administrator.")
      User.current = @admin
      @today ||= @admin.today
      EvmTools.without_mails do
        ActiveRecord::Base.transaction do
          EvmUserope.delete_project!(identifier)
          build_all
        end
      end
      @project
    end

    private

    # Identifier of the project this class makes.
    def identifier
      PROJECT_IDENTIFIER
    end

    # Name of the project this class makes.
    def project_name
      "EVM userope"
    end

    # Everything, in the order it depends on.
    def build_all
      prepare_records
      create_project
      create_members
      create_versioned_issues
      create_families
      create_single_issues
      create_setting
    end

    # The records of Redmine the issues need.
    def prepare_records
      @closed_status = IssueStatus.where(is_closed: true).order(:position).first
      @open_status = IssueStatus.where(is_closed: false).order(:position).first
      @priority = IssuePriority.default || IssuePriority.active.first
      @activity = TimeEntryActivity.default || TimeEntryActivity.active.first
      unless @closed_status && @open_status && @priority && @activity
        raise "Load the default data of Redmine first (rake redmine:load_default_data)."
      end

      @trackers = prepare_trackers
    end

    # The first trackers of Redmine. When there are too few, some are added,
    # with the workflow of the first one so that their status can be changed.
    def prepare_trackers
      trackers = Tracker.sorted.first(TRACKER_COUNT)
      number = 0
      while trackers.size < TRACKER_COUNT
        number += 1
        name = "#{TRACKER_NAME} #{number}"
        next if trackers.any? { |tracker| tracker.name == name }

        trackers << add_tracker(name, trackers.first)
      end
      trackers
    end

    # A new tracker, with the workflow of the source tracker.
    #
    # @param [String] name name of the tracker
    # @param [Tracker, nil] source tracker the workflow is copied from
    # @return [Tracker] tracker
    def add_tracker(name, source)
      tracker = Tracker.create!(name: name, default_status: @open_status)
      tracker.copy_workflow_rules(source) if source
      tracker
    end

    # The private project, with the trackers and the modules of the issues, the
    # time, the Gantt chart, the calendar and the plugin.
    def create_project
      @project = Project.create!(name: project_name, identifier: identifier, is_public: false,
                                 enabled_module_names: %w[issue_tracking time_tracking gantt calendar Issuevm],
                                 tracker_ids: @trackers.map(&:id))
    end

    # The assignees, made once and used again.
    def create_members
      role = Role.givable.find_by(assignable: true) || raise("There is no role whose members can be assigned.")
      @assignees = (1..ASSIGNEE_COUNT).map do |number|
        user = assignee(number)
        Member.create!(project: @project, principal: user, roles: [role])
        user
      end
    end

    # The assignee of a number: the user of the last run, or a new one (with a
    # random password, as nobody logs in as them).
    #
    # @param [Integer] number number of the assignee, from 1
    # @return [User] user
    def assignee(number)
      login = "#{ASSIGNEE_LOGIN}-#{number}"
      User.find_by(login: login) || begin
        password = SecureRandom.base58(32)
        User.create!(login: login, firstname: "Userope", lastname: "User #{number}", mail: "#{login}@example.com",
                     language: @admin.language.presence || Setting.default_language,
                     password: password, password_confirmation: password)
      end
    end

    # The issues of the versions. The due date of a version is that of its last issue.
    def create_versioned_issues
      periods(VERSION_COUNT * ISSUES_PER_VERSION).each_slice(ISSUES_PER_VERSION).with_index(1) do |slice, number|
        version = Version.create!(project: @project, name: "Version #{number}", effective_date: slice.last.last)
        slice.each_with_index do |period, i|
          create_work("Version #{number} issue #{i + 1}", period, fixed_version: version)
        end
      end
    end

    # The parents and their children. A parent has no hours of its own, and it
    # is closed when all its children are.
    def create_families
      periods(PARENT_COUNT * CHILDREN_PER_PARENT).each_slice(CHILDREN_PER_PARENT).with_index(1) do |slice, number|
        parent = create_issue("Parent #{number}", [slice.first.first, slice.last.last])
        slice.each_with_index do |period, i|
          create_work("Parent #{number} child #{i + 1}", period, parent_issue_id: parent.id)
        end
        # Redmine derives the done ratio of a parent while the children are made: none is set
        Issue.where(id: parent.id).update_all(done_ratio: 0)
        close(parent, slice.last.last) if slice.all? { |period| closed?(period) }
      end
    end

    # The issues without a version and a parent.
    def create_single_issues
      periods(SINGLE_COUNT).each.with_index(1) do |period, number|
        create_work("Issue #{number}", period, {})
      end
    end

    # The periods of so many issues, spread evenly over the range, the earliest first.
    #
    # @return [Array<Array(Date, Date)>] start date and due date of each
    def periods(count)
      first = @today - RANGE_DAYS
      # The last issue ends on the last day of the range
      starts = (2 * RANGE_DAYS) + 2 - ISSUE_DAYS
      Array.new(count) do |i|
        start_date = first + (i * starts / count)
        [start_date, start_date + ISSUE_DAYS - 1]
      end
    end

    def closed?(period)
      period.first < @today - RANGE_DAYS + CLOSED_DAYS
    end

    # An issue to work on, closed with its hours spent when it starts in the first days.
    def create_work(subject, period, attributes)
      tracker = @trackers[@sequence % @trackers.size]
      user = @assignees[@sequence % @assignees.size]
      @sequence += 1
      issue = create_issue(subject, period, attributes.merge(tracker: tracker, assigned_to: user,
                                                             estimated_hours: ISSUE_HOURS))
      return unless closed?(period)

      close(issue, period.last)
      TimeEntry.create!(project: @project, issue: issue, user: user, author: user, activity: @activity,
                        spent_on: period.last, hours: ISSUE_HOURS)
    end

    # An open issue of the project, over a period.
    #
    # @param [String] subject subject
    # @param [Array(Date, Date)] period start date and due date
    # @param [Hash] attributes other attributes, or values in place of the usual ones
    # @return [Issue] issue
    def create_issue(subject, period, attributes = {})
      Issue.create!({ project: @project, subject: subject, author: @admin, status: @open_status,
                      priority: @priority, tracker: @trackers.first,
                      start_date: period.first, due_date: period.last }.merge(attributes))
    end

    # Close the issue on a day, without setting its done ratio (saving the status
    # could set it, and would record today as the closed date).
    def close(issue, date)
      now = @admin.convert_time_to_user_timezone(Time.current)
      time = now.change(year: date.year, month: date.month, day: date.day, hour: 12)
      created = time - (date - issue.start_date + 1).to_i.days
      Issue.where(id: issue.id).update_all(status_id: @closed_status.id, closed_on: time, updated_on: time,
                                           created_on: created)
    end

    # The EVM setting, so that the EVM pages can be opened at once. The holidays
    # are not left out, as in the dates of the issues.
    def create_setting
      Evmsetting.create!(project_id: @project.id, user_id: @admin.id, view_forecast: true, etc_method: "method2",
                         basis_hours: 8, threshold_spi: 0.9, threshold_cpi: 0.9, threshold_cr: 0.9,
                         region: "jp", exclude_holidays: false)
    end
  end
end
