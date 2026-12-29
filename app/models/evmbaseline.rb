# baseline model: a snapshot of the plan (start date, due date and estimated
# hours of each issue) of a project, with its issues in EvmbaselineIssue.
class Evmbaseline < ApplicationRecord
  # Relations
  belongs_to :author, class_name: "User"
  belongs_to :project
  has_many :evmbaselineIssues, dependent: :delete_all
  # Validate
  validates :subject, presence: true

  # The baselines of a project, the newest first. The first one is the latest,
  # which the EVM pages use when no baseline is selected.
  scope :newest_first, ->(project) { where(project_id: project.id).order(created_on: :desc) }

  # The latest baseline of a project.
  #
  # @param [Project] project project
  # @return [Evmbaseline, nil] the latest baseline, nil when the project has none
  def self.latest_of(project)
    newest_first(project).first
  end

  # The period and the BAC of baselines, in one query (the list of the baselines).
  #
  # @param [Enumerable<Evmbaseline>] baselines baselines
  # @return [Hash{Integer => Array}] baseline id => minimum start date, maximum due date and BAC,
  #   as #minimum_start_date, #maximum_due_date and #bac. A baseline without issues is not in it
  def self.summaries(baselines)
    EvmbaselineIssue.where(evmbaseline_id: baselines.map(&:id)).group(:evmbaseline_id).
      pluck(:evmbaseline_id, Arel.sql("MIN(start_date)"), Arel.sql("MAX(due_date)"), Arel.sql("SUM(estimated_hours)")).
      # to_date: SQLite gives the dates of MIN and MAX as strings
      to_h { |id, first, last, hours| [id, [first&.to_date, last&.to_date, hours.to_f.round(1)]] }
  end

  # Minimum start date of baseline.
  #
  # @return [Date, nil] minimum of start date (nil when the baseline has no issues)
  def minimum_start_date
    evmbaselineIssues.minimum(:start_date)
  end

  # maximum due date of baseline.
  #
  # @return [Date, nil] maximum of due date (nil when the baseline has no issues)
  def maximum_due_date
    evmbaselineIssues.maximum(:due_date)
  end

  # BAC of baseline.
  #
  # @return [Numeric] BAC of baseline (total estimated hours, to 0.1 hour)
  def bac
    evmbaselineIssues.sum(:estimated_hours).round(1)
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
end
