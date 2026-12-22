# project evmreport model: a report of the EVM of a project on a status date,
# with the EVM values of that day.
class ProjectEvmreport < ApplicationRecord
  # Relations
  belongs_to :author, class_name: "User"
  belongs_to :project

  # Validate
  # Kept: the association is not required by default in the models of this plugin (records can
  # be saved without the user, too), so the presence of the project is checked here.
  validates :project_id,
            presence: true # rubocop:disable Rails/RedundantPresenceValidationOnBelongsTo

  validates :status_date,
            presence: true

  validates :report_text,
            presence: true

  # for activity page.
  acts_as_event title: :activity_title,
                description: :report_text,
                datetime: :updated_on,
                type: Proc.new { |o| "evmreports-#{o.created_on < o.updated_on ? 'edit' : 'new'}" },
                url: Proc.new { |o| { controller: "evmreports", action: :show, project_id: o.project, id: o.id } }

  acts_as_activity_provider scope: proc { joins(:project) },
                            permission: :view_project_evmreports,
                            type: "project_evmreport",
                            author_key: :author_id

  # for search.
  acts_as_searchable columns: ["#{table_name}.report_text"],
                     preload: :project,
                     date_column: :updated_on
  # scope: the reports of a project, the latest status date first
  scope :list,
        ->(project_id) { where(project_id: project_id).order(status_date: :DESC).order(created_on: :DESC) }

  # scope: the reports before a status date
  scope :previous,
        ->(status_date) { where(status_date: ...status_date) }

  # scope: the reports of the projects the user may view them in
  scope :visible,
        lambda { |*args|
          joins(:project).where(Project.allowed_to_condition(args.shift || User.current,
                                                             :view_project_evmreports, *args))
        }

  # Title on the activity page: edited when it was updated after it was created.
  #
  # @return [String] title
  def activity_title
    l(created_on < updated_on ? :label_activity_message_report_edit : :label_activity_message_report_new)
  end
end
