# project evmreport model: a report of the EVM of a project on a status date,
# with the EVM values of that day.
class ProjectEvmreport < ApplicationRecord
  # Relations
  belongs_to :author, class_name: "User"
  belongs_to :project
  # The files of the report text (images)
  include EvmAttachable

  evm_acts_as_attachable "evmreports", :manage_project_evmreports

  # Validate
  # Kept: the association is not required by default in the models of this plugin (records can
  # be saved without the user, too), so the presence of the project is checked here.
  validates :project_id,
            presence: true # rubocop:disable Rails/RedundantPresenceValidationOnBelongsTo

  validates :status_date,
            presence: true

  # As the basis date of the pages: the days between two reports are counted one by one, so a
  # date far away would take very long. Only a date that is set or changed is checked.
  validates :status_date,
            inclusion: { in: ->(_report) { BaseevmController::BASIS_DATE_RANGE } },
            allow_nil: true,
            if: :will_save_change_to_status_date?

  validates :report_text,
            presence: true

  # As the description of a baseline: only a text that is set or changed is checked.
  validates :report_text,
            length: { maximum: Evmbaseline::TEXT_MAX_LENGTH },
            if: :will_save_change_to_report_text?

  # The unit of the EVM values: the one of the setting when the report was written
  # (013_add_evm_unit_to_project_evmreports.rb).
  validates :evm_unit,
            inclusion: { in: Evmsetting::DISPLAY_UNITS }

  # The largest EVM value of a report, either side of zero: far more than a project has, and
  # within the float columns of MySQL. It also leaves out Infinity ("1e999").
  VALUE_LIMIT = 1_000_000_000
  # The EVM values of a report, in its unit (evm_unit).
  VALUE_NAMES = %i[bac pv ev ac sv cv].freeze
  # The columns of these values
  EVM_VALUES = VALUE_NAMES.map { |name| :"evm_#{name}" }.freeze

  # Not "in:": Redmine has no message of its own for it, so it would be in English in every language.
  validates(*EVM_VALUES,
            numericality: { greater_than_or_equal_to: -VALUE_LIMIT, less_than_or_equal_to: VALUE_LIMIT },
            allow_nil: true)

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
        ->(project_id) { where(project_id: project_id).order(status_date: :DESC, created_on: :DESC, id: :DESC) }

  # scope: the reports before a status date (none without a status date)
  scope :previous,
        ->(status_date) { status_date ? where(status_date: ...status_date) : none }

  # scope: the reports of the projects the user may view them in
  scope :visible,
        lambda { |*args|
          joins(:project).where(Project.allowed_to_condition(args.shift || User.current,
                                                             :view_project_evmreports, *args))
        }

  # Set the EVM values from hours, in the unit of the setting. A value that is not given, or that
  # is not a finite number, stays empty.
  #
  # @param [Hash] hours bac, pv, ev, ac, sv and cv in hours (numbers, or strings as a request gives them)
  # @param [Hash] cfg_param params (:display_unit "hour" or "day", :working_hours hours per day)
  def assign_evm_hours(hours, cfg_param)
    self.evm_unit = cfg_param[:display_unit]
    hours_per_unit = evm_unit == "day" ? cfg_param[:working_hours] : 1
    EVM_VALUES.each do |attribute|
      value = Float(hours[attribute.to_s.delete_prefix("evm_")].to_s, exception: false)
      self[attribute] = value.fdiv(hours_per_unit).round(1) if value&.finite?
    end
  end

  # An EVM value of the report in a unit, to compare reports of different units.
  #
  # @param [Symbol] attribute one of EVM_VALUES
  # @param [String] unit "hour" or "day"
  # @param [Numeric] working_hours hours per day
  # @return [Float, nil] value, nil when the report has none
  def evm_value_in(attribute, unit, working_hours)
    value = self[attribute]
    return value if value.nil? || unit == evm_unit

    unit == "day" ? value.fdiv(working_hours) : value * working_hours
  end

  # Copy the files of the previous report that the report text uses, so that its images are
  # shown in this report too. A copy is a file of its own: deleting it does not delete the one
  # of the previous report (Redmine keeps the file on the disk while one of them uses it).
  # Of files of the same name only the latest is copied, and none when the report has its own
  # file of that name.
  #
  # @param [ProjectEvmreport, nil] previous previous report
  def copy_used_attachments_from(previous)
    return unless previous

    used_attachments_of(previous).each { |attachment| attachments << attachment.copy }
  end

  # Title on the activity page: edited when it was updated after it was created.
  #
  # @return [String] title
  def activity_title
    l(created_on < updated_on ? :label_activity_message_report_edit : :label_activity_message_report_new)
  end

  private

  # The files of the previous report to copy (see #copy_used_attachments_from).
  #
  # @param [ProjectEvmreport] previous previous report
  # @return [Array<Attachment>]
  def used_attachments_of(previous)
    own = attachments.map { |attachment| attachment.filename.downcase }
    latest_attachments(previous).select do |name, attachment|
      own.exclude?(name) && text_uses?(attachment.filename)
    end.values
  end

  # The attached files of a report, the latest of those of the same name.
  #
  # @param [ProjectEvmreport] report report
  # @return [Hash{String => Attachment}] file name in lower case => attachment
  def latest_attachments(report)
    report.attachments.to_a.index_by { |attachment| attachment.filename.downcase }
  end

  # Whether the report text names the file, as it is or percent-encoded (the markup that
  # Redmine inserts for a pasted or dropped image).
  #
  # @param [String] filename name of a file
  # @return [Boolean]
  def text_uses?(filename)
    # not a part of a longer name, as "a.png" in "v1.a.png" or "a.png.bak"; a dot that ends a
    # sentence does not make the name longer
    name = /(?<![A-Za-z0-9_.-])#{Regexp.escape(filename)}(?![A-Za-z0-9_]|[.-][A-Za-z0-9_])/i
    # unlike CGI.unescape, a "+" of a name stays a "+"
    [report_text.to_s, URI::DEFAULT_PARSER.unescape(report_text.to_s).scrub].any? { |text| text.match?(name) }
  end
end
