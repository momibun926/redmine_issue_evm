module EvmBenchmark
  # Makes a project of its own with many issues, for the measurement.
  #
  # The data is the same every time (the random numbers have a fixed seed).
  # 10% of the issues are parents, each with 8 children; the rest has no
  # parent. About half of the issues are closed, 30% are in progress (with the
  # journals of the done ratio) and the rest is not started. They have time
  # entries, the dates are spread over about a year, 5% have no due date (the
  # due date of the version is used) and there are 5 versions. The leaf issues
  # are given to 5 assignees in turn (one in eight has no assignee) and to
  # every tracker of the project in turn, so that the pages by assignee and by
  # tracker have as many items as a real project.
  class Seeder
    # Children of a parent issue
    CHILDREN_PER_PARENT = 8
    # Number of the versions
    VERSION_COUNT = 5
    # Number of the assignees (users who are members of the project)
    ASSIGNEE_COUNT = 5
    # One leaf issue in this number has no assignee
    UNASSIGNED_EVERY = 8
    # Login of the assignees (cleanup deletes the users that start with it)
    ASSIGNEE_LOGIN = "evm-benchmark-user".freeze
    # Mark of the journals made here
    JOURNAL_MARK = "evm-benchmark".freeze

    # @param [Integer] issue_count number of the issues
    # @param [Integer] seed seed of the random numbers
    def initialize(issue_count, seed: 20_261_217)
      @issue_count = issue_count
      @random = Random.new(seed)
      @today = Date.current
      @journal_rows = []
      @time_rows = []
      @leaf_sequence = 0
    end

    # Make the project, the issues and the plugin's records.
    #
    # @return [Project] project
    def run
      if EvmBenchmark.project
        raise "The project #{PROJECT_IDENTIFIER} exists. Run redmine_issue_evm:benchmark:cleanup first."
      end

      @admin = User.active.find_by!(admin: true)
      User.current = @admin
      without_mails { ActiveRecord::Base.transaction { build_all } }
      @project
    end

    private

    # Neither compose nor send the notification mails of Redmine: composing them took more than
    # half of the time. Turning the deliveries off is not enough (a mail is composed all the
    # same), so the jobs of the mails are only collected, not performed. The settings of Redmine
    # are not changed.
    def without_mails(&)
      adapter = Mailer::DeliveryJob.queue_adapter
      Mailer::DeliveryJob.queue_adapter = :test
      Mailer.with_deliveries(false, &)
    ensure
      Mailer::DeliveryJob.queue_adapter = adapter
    end

    # Everything, in the order it depends on.
    def build_all
      create_project
      create_assignees
      create_versions
      create_issues
      insert_journals
      insert_time_entries
      create_setting
      create_baseline
    end

    # The project, with the modules the pages need and every tracker.
    def create_project
      @project = Project.create!(name: "EVM benchmark", identifier: PROJECT_IDENTIFIER, is_public: false,
                                 enabled_module_names: %w[issue_tracking time_tracking Issuevm],
                                 tracker_ids: Tracker.pluck(:id))
      @activity_id = TimeEntryActivity.active.first&.id || raise("There is no time entry activity.")
    end

    # Users who are members of the project, to be assigned the issues. Made by Redmine (the
    # validation of an issue accepts an assignee who is a member with a role that can be assigned).
    def create_assignees
      role = Role.givable.find_by(assignable: true) || raise("There is no role whose members can be assigned.")
      @assignees = Array.new(ASSIGNEE_COUNT) do |i|
        user = User.create!(login: "#{ASSIGNEE_LOGIN}-#{i + 1}", firstname: "Bench", lastname: "User #{i + 1}",
                            mail: "#{ASSIGNEE_LOGIN}-#{i + 1}@example.com", language: "en",
                            password: "benchmark-password", password_confirmation: "benchmark-password")
        Member.create!(project: @project, user: user, role_ids: [role.id])
        user
      end
      @trackers = @project.trackers.order(:position).to_a
    end

    # The versions, their due dates 45 days apart (the first one is in the past).
    def create_versions
      @versions = Array.new(VERSION_COUNT) do |i|
        Version.create!(project: @project, name: "Release #{i + 1}", effective_date: @today + ((i - 1) * 45))
      end
    end

    # Parents first, then the children of each parent, then the rest.
    def create_issues
      @open_status_id = IssueStatus.where(is_closed: false).order(:position).first.id
      @closed_status_id = IssueStatus.where(is_closed: true).order(:position).first.id
      parent_count = @issue_count / 10
      child_count = [parent_count * CHILDREN_PER_PARENT, @issue_count - parent_count].min
      parents = Array.new(parent_count) { |i| create_issue("Parent #{i + 1}", @today, @today + 1) }
      leaves = Array.new(child_count) { |i| create_leaf("Child #{i + 1}", parents[i / CHILDREN_PER_PARENT]) }
      leaves += Array.new(@issue_count - parent_count - child_count) { |i| create_leaf("Issue #{i + 1}") }
      leaves.each { |leaf| finish_leaf(leaf) }
      parents.each { |parent| finish_parent(parent) }
    end

    # An issue made by Redmine (the tree of the parents is made by it).
    def create_issue(subject, start_date, due_date, attributes = {})
      Issue.create!({ project: @project, tracker_id: @project.trackers.first.id, status_id: @open_status_id,
                      priority_id: IssuePriority.default&.id || IssuePriority.first.id, author: @admin,
                      subject: subject, start_date: start_date, due_date: due_date }.merge(attributes))
    end

    # A leaf issue with dates, hours and a version.
    #
    # @return [Hash] issue and its plan
    def create_leaf(subject, parent = nil)
      start_date = @today - 180 + @random.rand(0..240)
      due_date = start_date + (@random.rand < 0.1 ? @random.rand(30..90) : @random.rand(1..21))
      version = @random.rand < 0.7 ? @versions.sample(random: @random) : nil
      due_date = nil if no_due_date?(version, start_date)
      issue = create_issue(subject, start_date, due_date, estimated_hours: @random.rand(2..40),
                                                          fixed_version: version, parent_issue_id: parent&.id,
                                                          **assignee_and_tracker)
      { issue: issue, start_date: start_date, end_date: due_date || version.effective_date }
    end

    # The assignee and the tracker of the next leaf issue: in turn, not at random, so that the random
    # numbers (and with them the rest of the data) are the same as without them.
    #
    # @return [Hash] assigned_to_id (nil for one in UNASSIGNED_EVERY) and tracker_id
    def assignee_and_tracker
      @leaf_sequence += 1
      assignee = (@leaf_sequence % UNASSIGNED_EVERY).zero? ? nil : @assignees[@leaf_sequence % @assignees.size]
      { assigned_to_id: assignee&.id, tracker_id: @trackers[@leaf_sequence % @trackers.size].id }
    end

    # About 7% of the issues that have a version have no due date: the due date of the version is
    # used, so it must not be before the start date.
    def no_due_date?(version, start_date)
      version.present? && version.effective_date >= start_date && @random.rand < 0.07
    end

    # Status, done ratio, closed date, journals and time entries of a leaf.
    def finish_leaf(leaf)
      issue = leaf[:issue]
      start_date = leaf[:start_date]
      attributes = { created_on: start_date.beginning_of_day - 1.day }
      if start_date <= @today
        roll = @random.rand
        attributes.merge!(progress_attributes(leaf, roll)) if roll < 0.8
      end
      Issue.where(id: issue.id).update_all(attributes)
    end

    # Closed (roll < 0.5) or in progress (the rest).
    #
    # @return [Hash] columns of the issue
    def progress_attributes(leaf, roll)
      issue = leaf[:issue]
      start_date = leaf[:start_date]
      if roll < 0.5
        span = [(leaf[:end_date] - start_date).to_i, 0].max + 3
        close_date = [start_date + @random.rand(0..span), @today].min
        add_progress(issue, start_date, close_date, @random.rand(0..2), 100)
        add_time_entries(issue, start_date, close_date)
        { status_id: @closed_status_id, done_ratio: 100, closed_on: utc_time(close_date, 3) }
      else
        ratio = add_progress(issue, start_date, @today, @random.rand(1..4), nil)
        add_time_entries(issue, start_date, @today)
        { status_id: @open_status_id, done_ratio: ratio }
      end
    end

    # Queue journals that raise the done ratio.
    #
    # @return [Integer] done ratio after the last journal
    def add_progress(issue, start_date, last_date, count, max_ratio)
      ratios = Array.new(count) { @random.rand(1..9) * 10 }.uniq.sort
      ratios = ratios.reject { |ratio| max_ratio && ratio >= max_ratio }
      span = [(last_date - start_date).to_i, 1].max
      before = 0
      ratios.each_with_index do |ratio, i|
        day = start_date + (span * (i + 1) / (ratios.size + 1))
        @journal_rows << { issue_id: issue.id, day: day, old: before, new: ratio }
        before = ratio
      end
      before
    end

    # Queue time entries between two dates.
    def add_time_entries(issue, from, to)
      span = [(to - from).to_i, 0].max
      @random.rand(1..4).times do
        @time_rows << { project_id: @project.id, issue_id: issue.id, spent_on: from + @random.rand(0..span),
                        hours: @random.rand(1..8).to_f }
      end
    end

    # The dates of a parent are those of its children, it has no hours of its own.
    def finish_parent(parent)
      children = Issue.where(parent_id: parent.id)
      Issue.where(id: parent.id).update_all(
        start_date: children.minimum(:start_date), due_date: children.maximum(:due_date),
        estimated_hours: nil, done_ratio: 0, status_id: @open_status_id, closed_on: nil
      )
    end

    # Journals and their details, in two INSERTs.
    def insert_journals
      return if @journal_rows.empty?

      rows = @journal_rows.each_with_index.map do |row, i|
        created = utc_time(row[:day], 2)
        { journalized_id: row[:issue_id], journalized_type: "Issue", user_id: @admin.id,
          notes: "#{JOURNAL_MARK}:#{i}", private_notes: false, created_on: created, updated_on: created }
      end
      Journal.insert_all(rows)
      ids = Journal.where("notes LIKE ?", "#{JOURNAL_MARK}:%").pluck(:notes, :id).to_h
      details = @journal_rows.each_with_index.map do |row, i|
        { journal_id: ids.fetch("#{JOURNAL_MARK}:#{i}"), property: "attr", prop_key: "done_ratio",
          old_value: row[:old].to_s, value: row[:new].to_s }
      end
      JournalDetail.insert_all(details)
    end

    # Time entries, in one INSERT.
    def insert_time_entries
      return if @time_rows.empty?

      now = Time.current
      rows = @time_rows.map do |row|
        date = row[:spent_on]
        row.merge(author_id: @admin.id, user_id: @admin.id, activity_id: @activity_id, comments: "",
                  tyear: date.year, tmonth: date.month, tweek: date.cweek, created_on: now, updated_on: now)
      end
      TimeEntry.insert_all(rows)
    end

    # A time of a date, in UTC (the date of the time zone of the server does not change it).
    def utc_time(date, hour)
      Time.utc(date.year, date.month, date.day, hour)
    end

    # The EVM setting of the project (the holidays of Japan left out).
    def create_setting
      Evmsetting.create!(project_id: @project.id, user_id: @admin.id, view_forecast: true, etc_method: "method2",
                         basis_hours: 8, threshold_spi: 0.9, threshold_cpi: 0.9, threshold_cr: 0.9,
                         region: "jp", exclude_holidays: true)
    end

    # A baseline of the plan now, made the way EvmbaselinesController does.
    def create_baseline
      baseline = Evmbaseline.create!(project_id: @project.id, subject: "Benchmark baseline", author_id: @admin.id,
                                     description: "The plan of the benchmark data.",
                                     based_on: @today,
                                     updated_on: Time.now.utc)
      version_dates = @versions.to_h { |version| [version.id, version.effective_date] }
      rows = Issue.where(project_id: @project.id).where.not(start_date: nil).map do |issue|
        { evmbaseline_id: baseline.id, issue_id: issue.id, start_date: issue.start_date,
          due_date: issue.due_date || version_dates[issue.fixed_version_id],
          estimated_hours: issue.estimated_hours, leaf: issue.leaf? }
      end
      EvmbaselineIssue.insert_all(rows)
    end
  end
end
