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

  # The EVM values of a report (days). They are finite numbers: the range leaves out a number
  # too large for a float ("1e999", which becomes Infinity).
  EVM_VALUES = %i[evm_bac evm_pv evm_ev evm_ac evm_sv evm_cv].freeze

  validates(*EVM_VALUES, numericality: { in: -Float::MAX..Float::MAX }, allow_nil: true)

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

  # scope: the reports before a status date (none without a status date)
  scope :previous,
        ->(status_date) { status_date ? where(status_date: ...status_date) : none }

  # scope: the reports of the projects the user may view them in
  scope :visible,
        lambda { |*args|
          joins(:project).where(Project.allowed_to_condition(args.shift || User.current,
                                                             :view_project_evmreports, *args))
        }

  # Set the EVM values from hours, in days of working hours. They stay as they are without
  # working hours: there is nothing to divide by.
  #
  # @param [Hash] hours bac, pv, ev, ac, sv and cv in hours (numbers, or strings as a request gives them)
  # @param [Numeric] working_hours hours per day
  def assign_evm_hours(hours, working_hours)
    return unless working_hours.positive?

    EVM_VALUES.each do |attribute|
      self[attribute] = hours[attribute.to_s.delete_prefix("evm_")].to_f.fdiv(working_hours).round(1)
    end
  end

  # Title on the activity page: edited when it was updated after it was created.
  #
  # @return [String] title
  def activity_title
    l(created_on < updated_on ? :label_activity_message_report_edit : :label_activity_message_report_new)
  end
end
