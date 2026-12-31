module EvmUserope
  # The data of Seeder, with what is added by hand to check the screens. The added
  # issues have subjects that say what they are for.
  #
  # * An issue without a start date (excluded), hours of its own on "Parent 1",
  #   issues over their estimate (closed and open) and overdue issues.
  # * Every other open issue that has started is in progress, with a done ratio
  #   and spent time.
  # * A baseline, and changes of the plan after it: an issue changed, one added
  #   and one that is no longer a target.
  # * A version and subjects too long for the lists.
  # * Users with other permissions (see MEMBERS), who can log in.
  class FullSeeder < Seeder
    # The users to check the permissions with: the end of the login => the name of
    # their role and its permissions. The one without a role is not a member.
    MEMBERS = {
      "tab" => ["EVM tab only", %i[view_issues view_time_entries view_evms]],
      "view" => ["EVM view", %i[view_issues view_time_entries view_evms view_evmbaselines view_project_evmreports]],
      "noevm" => ["without EVM", %i[view_issues view_time_entries]],
      "outsider" => nil
    }.freeze
    # Done ratios of the issues in progress, in turn
    DONE_RATIOS = [25, 50, 75].freeze
    # Added to a name to make it too long for the lists
    LONG_NAME = "with a very long name that the lists have to shorten".freeze

    # Password of the users of MEMBERS
    attr_reader :password

    # @param [Date, nil] today day the dates are around (nil: today of the administrator)
    # @param [String, nil] password password of the users of MEMBERS (nil: a random one)
    def initialize(today: nil, password: nil)
      super(today: today)
      @password = password || SecureRandom.base58(12)
    end

    private

    def identifier
      FULL_PROJECT_IDENTIFIER
    end

    def project_name
      "EVM userope (full)"
    end

    def build_all
      super
      @in_progress_status = IssueStatus.where(is_closed: false).where.not(id: @open_status.id).order(:position).first ||
                            @open_status
      start_progress
      add_cases
      lengthen_names
      create_baseline
      change_plan
      create_users
    end

    # Every other open issue that has started: a done ratio and the hours of it.
    def start_progress
      scope = Issue.where(project_id: @project.id, start_date: ..@today)
      started = scope.open.where.not(estimated_hours: nil).order(:id).to_a
      started.values_at(*(0...started.size).step(2)).each_with_index do |issue, i|
        ratio = DONE_RATIOS[i % DONE_RATIOS.size]
        progress(issue, ratio, issue.start_date)
        spend(issue, issue.start_date, ISSUE_HOURS * ratio / 100)
      end
    end

    # The issues that are otherwise added by hand.
    def add_cases
      Issue.where(project_id: @project.id, subject: "Parent 1").update_all(estimated_hours: 8)
      add_case("Excluded: no start date", [nil, @today + 2])
      over = add_case("Over estimate: closed", [@today - 5, @today - 4])
      spend(over, @today - 4, ISSUE_HOURS + 4)
      close(over, @today - 4)
      over = add_case("Over estimate: open", [@today - 1, @today + 2])
      progress(over, 50, @today - 1)
      spend(over, @today, ISSUE_HOURS + 1)
      late = add_case("Overdue: in progress", [@today - 6, @today - 4])
      progress(late, 50, @today - 5)
      spend(late, @today - 5, ISSUE_HOURS / 2)
      add_case("Overdue: not started", [@today - 4, @today - 2])
    end

    def lengthen_names
      version = Version.where(project_id: @project.id).order(:id).last
      version.update!(name: "#{version.name} #{LONG_NAME}".first(60))
      add_case("Long subject: an issue #{LONG_NAME}, so that the column of the subject cuts it off",
               [@today - 3, @today - 1], fixed_version: version)
    end

    # A baseline of the plan so far, as the page of a new baseline saves it,
    # after the issues whose plan changes later.
    def create_baseline
      @changed = add_case("Baseline: changed later", [@today + 1, @today + 2])
      @removed = add_case("Baseline: start date removed later", [@today + 1, @today + 3])
      made = @admin.convert_time_to_user_timezone(Time.current) - (Time.current.to_date - @today + RANGE_DAYS).to_i.days
      baseline = Evmbaseline.create!(project: @project, author: @admin, subject: "Userope baseline",
                                     description: "The plan before the changes.", based_on: @today - RANGE_DAYS,
                                     created_on: made, updated_on: made)
      EvmbaselineIssue.insert_all(baseline_rows(baseline))
    end

    def baseline_rows(baseline)
      issues = Object.new.extend(IssueDataFetcher).evm_issues(@project).to_a
      version_dates = EvmVersionDueDates.of(issues)
      issues.map do |issue|
        { evmbaseline_id: baseline.id, issue_id: issue.id, start_date: issue.start_date,
          due_date: issue.due_date || version_dates[issue.fixed_version_id],
          estimated_hours: issue.estimated_hours, leaf: issue.leaf? }
      end
    end

    def change_plan
      Issue.where(id: @changed.id).update_all(due_date: @today + 4, estimated_hours: ISSUE_HOURS + 8)
      Issue.where(id: @removed.id).update_all(start_date: nil)
      add_case("Baseline: added later", [@today + 2, @today + 3])
    end

    # The users of MEMBERS, made once and used again, with the password of this run.
    def create_users
      MEMBERS.each do |key, (role_name, permissions)|
        user = User.find_by(login: "#{ASSIGNEE_LOGIN}-#{key}") || new_user(key)
        user.update!(password: password, password_confirmation: password, must_change_passwd: false,
                     status: User::STATUS_ACTIVE)
        Member.create!(project: @project, principal: user, roles: [role(role_name, permissions)]) if role_name
      end
    end

    def new_user(key)
      login = "#{ASSIGNEE_LOGIN}-#{key}"
      User.new(firstname: "Userope", lastname: key.capitalize, mail: "#{login}@example.com",
               language: @admin.language.presence || Setting.default_language).tap { |user| user.login = login }
    end

    # A role of the tool. Nobody is assigned issues with it.
    def role(name, permissions)
      role = Role.find_or_initialize_by(name: "#{ROLE_NAME} #{name}")
      role.update!(permissions: permissions, assignable: false)
      role
    end

    # An issue of one of the added cases, of the first assignee.
    def add_case(subject, period, attributes = {})
      create_issue(subject, period, { assigned_to: @assignees.first, estimated_hours: ISSUE_HOURS }.merge(attributes))
    end

    def spend(issue, date, hours)
      TimeEntry.create!(project: @project, issue: issue, user: issue.assigned_to, author: issue.assigned_to,
                        activity: @activity, spent_on: date, hours: hours)
    end

    # A done ratio set on a day, with its journal: the EV is earned from the
    # journals, so the columns are written directly (saving would record today).
    def progress(issue, ratio, date)
      journal = Journal.new(journalized: issue, user: @admin, notes: "")
      journal.details << JournalDetail.new(property: "attr", prop_key: "done_ratio", old_value: "0",
                                           value: ratio.to_s)
      journal.details << JournalDetail.new(property: "attr", prop_key: "status_id", old_value: @open_status.id.to_s,
                                           value: @in_progress_status.id.to_s)
      journal.save!
      time = @admin.convert_time_to_user_timezone(Time.current).change(year: date.year, month: date.month,
                                                                       day: date.day, hour: 12)
      journal.update_columns(created_on: time)
      Issue.where(id: issue.id).update_all(done_ratio: ratio, status_id: @in_progress_status.id, updated_on: time)
    end
  end
end
