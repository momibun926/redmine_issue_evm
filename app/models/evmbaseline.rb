# baseline model: a snapshot of the plan (start date, due date and estimated
# hours of each issue) of a project, with its issues in EvmbaselineIssue.
class Evmbaseline < ApplicationRecord
  # Relations
  belongs_to :author, class_name: "User"
  belongs_to :project
  has_many :evmbaselineIssues, dependent: :delete_all
  # The files of the description (images)
  include EvmAttachable

  evm_acts_as_attachable "evmbaselines", :manage_evmbaselines
  # Validate
  # the form requires them, and a request that does not come from it must give them too
  validates :subject, :based_on, :description, presence: true

  # The longest name, that of the column (and of the subject of an issue of Redmine).
  SUBJECT_MAX_LENGTH = 255
  # The longest text (the description of a baseline, the text of a report): the text columns of
  # MySQL hold 65,535 bytes, and a character takes up to 4 of them.
  TEXT_MAX_LENGTH = 16_000

  # The dates that the date columns of MySQL hold.
  BASED_ON_RANGE = (Date.new(1000, 1, 1)..Date.new(9999, 12, 31))

  validates :based_on,
            comparison: { greater_than_or_equal_to: BASED_ON_RANGE.begin, less_than_or_equal_to: BASED_ON_RANGE.end },
            allow_blank: true, if: :will_save_change_to_based_on?

  # Only a text that is set or changed is checked: a longer one that is already saved
  # (PostgreSQL has no limit) does not stop the change of the other fields.
  validates :subject, length: { maximum: SUBJECT_MAX_LENGTH }, if: :will_save_change_to_subject?
  validates :description, length: { maximum: TEXT_MAX_LENGTH }, if: :will_save_change_to_description?

  # The baselines of a project, the newest first. The first one is the latest,
  # which the EVM pages use when no baseline is selected (of those of the same time, the one
  # saved last).
  scope :newest_first, ->(project) { where(project_id: project.id).order(created_on: :desc, id: :desc) }

  # The latest baseline of a project.
  #
  # @param [Project] project project
  # @return [Evmbaseline, nil] the latest baseline, nil when the project has none
  def self.latest_of(project)
    newest_first(project).first
  end

  # The issues of a baseline that its period and BAC are of, as the EVM calculation takes
  # them (see EvmPlanPeriod): those with both dates, and of them those with
  # estimated hours, all of them when none has hours.
  DATED = "start_date <= due_date".freeze
  PLANNED = "#{DATED} AND estimated_hours > 0".freeze

  # The period and the BAC of baselines, in one query (the list of the baselines).
  #
  # @param [Enumerable<Evmbaseline>] baselines baselines
  # @return [Hash{Integer => Array}] baseline id => planned start date, planned due date and BAC,
  #   as #minimum_start_date, #maximum_due_date and #bac. A baseline without issues is not in it
  def self.summaries(baselines)
    EvmbaselineIssue.where(evmbaseline_id: baselines.map(&:id)).group(:evmbaseline_id).
      pluck(:evmbaseline_id, Arel.sql(period_sql("MIN", "start_date")), Arel.sql(period_sql("MAX", "due_date")),
            Arel.sql("SUM(CASE WHEN #{DATED} THEN estimated_hours END)")).
      # to_date: SQLite gives the dates of MIN and MAX as strings
      to_h { |id, first, last, hours| [id, [first&.to_date, last&.to_date, hours.to_f.round(1)]] }
  end

  # @param [String] function MIN or MAX
  # @param [String] column start_date or due_date
  # @return [String] SQL of one end of the period
  def self.period_sql(function, column)
    "COALESCE(#{function}(CASE WHEN #{PLANNED} THEN #{column} END), " \
      "#{function}(CASE WHEN #{DATED} THEN #{column} END))"
  end
  private_class_method :period_sql

  # Planned start date of baseline.
  #
  # @return [Date, nil] (nil when the baseline has no issues)
  def minimum_start_date
    summary[0]
  end

  # Planned due date of baseline.
  #
  # @return [Date, nil] (nil when the baseline has no issues)
  def maximum_due_date
    summary[1]
  end

  # BAC of baseline.
  #
  # @return [Numeric] BAC of baseline (estimated hours of its plan, to 0.1 hour)
  def bac
    summary[2] || 0.0
  end

  # The summary is read again, too.
  def reload(...)
    @summary = nil
    super
  end

  # for activity page.
  acts_as_event title: :activity_title,
                description: :description,
                datetime: :updated_on,
                type: Proc.new { |o| "evmbaseline-#{o.created_on < o.updated_on ? 'edit' : 'new'}" },
                url: Proc.new { |o| { controller: "evmbaselines", action: :show, project_id: o.project, id: o.id } }

  acts_as_activity_provider scope: proc { joins(:project) },
                            permission: :view_evmbaselines,
                            type: "evmbaseline",
                            author_key: :author_id

  # for search.
  acts_as_searchable columns: ["#{table_name}.subject", "#{table_name}.description"],
                     preload: :project,
                     date_column: :updated_on
  # scope: the baselines of the projects the user may view them in
  scope :visible,
        lambda { |*args|
          joins(:project).where(Project.allowed_to_condition(args.shift || User.current, :view_evmbaselines, *args))
        }

  # Title on the activity page: edited when it was updated after it was created.
  #
  # @return [String] title
  def activity_title
    l(created_on < updated_on ? :label_activity_message_edit : :label_activity_message_new)
  end

  private

  # The period and the BAC, read once for the three of them (see .summaries).
  #
  # @return [Array] planned start date, planned due date and BAC; empty when the baseline has no issues
  def summary
    @summary ||= self.class.summaries([self]).fetch(id, [])
  end
end
