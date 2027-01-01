# Evm Reports controller.
# This controller provides the report pages: the reports of the EVM of the
# project on a status date (one for each date), written from the main page.
#
class EvmreportsController < BaseevmController
  # menu
  menu_item :issuevm
  # Permissions: view_project_evmreports / manage_project_evmreports (init.rb)
  before_action :authorize
  # The pages of a report need the setting (its unit and working days), as the main page
  before_action :redirect_to_new_setting, except: %i[index destroy], if: -> { @evm_setting.blank? }
  # The report of the project in the URL: one of another project is not found
  before_action :find_report, only: %i[show edit update destroy]
  # The baseline of the request must be one of the project in the URL, too
  before_action :check_baseline, only: %i[new create update]
  # index for evm report
  #
  def index
    @evm_report = ProjectEvmreport.list(@project.id)
  end

  # View of report
  #
  def show
    # previous report and baseline
    previous_report_and_baseline_data
  end

  # Form of a new report, with the EVM values the main page hands over (in hours: the report
  # has them in the unit of the setting) and the text of the previous report
  #
  def new
    @evm_report = ProjectEvmreport.new(project_id: @project.id, baseline_id: params[:baseline_id],
                                       status_date: requested_status_date)
    @evm_report.assign_evm_hours(params, @cfg_param)
    # previous report and baseline
    previous_report_and_baseline_data
    # Set previous report text
    @evm_report.report_text = @evm_report_prev.report_text
  end

  # Edit report
  #
  def edit
    # previous report and baseline
    previous_report_and_baseline_data
  end

  # Create report (the other reports of the same status date are deleted)
  #
  def create
    @evm_report = build_report
    if save_in_place_of_same_date(@evm_report)
      redirect_to_list(l(:notice_successful_create), @evm_report)
    else
      previous_report_and_baseline_data
      render :new
    end
  end

  # Update report
  #
  def update
    # The updater is saved together with the values.
    # The status date stays: there is one report for each date (see #create).
    @evm_report.assign_attributes(evm_report_params.except(:status_date))
    stamp_updater(@evm_report)
    if @evm_report.save
      redirect_to_list(l(:notice_successful_update), @evm_report)
    else
      previous_report_and_baseline_data
      render :edit
    end
  end

  # Delete report
  #
  def destroy
    @evm_report.destroy
    redirect_to_list(l(:notice_successful_delete))
  end

  private

  # Go to the list of the reports after a change, with the message. The list goes
  # back to the main page the chain of pages began at, whatever this page was opened
  # from (the main page, the list itself).
  #
  # @param [String] notice the message
  # @param [ProjectEvmreport, nil] saved the report that was saved: its row is shown in the list
  def redirect_to_list(notice, saved = nil)
    flash.update(notice: notice, evm_highlight_id: saved&.id)
    redirect_to({ action: :index, back_url: evm_main_back_url }.compact)
  end

  # Find the report of the request in the project of the URL (not found when it belongs to
  # another project, as when there is no such report).
  #
  def find_report
    @evm_report = ProjectEvmreport.find_by(id: params[:id], project_id: @project.id)
    render_404 unless @evm_report
  end

  # A baseline that is not of this project is not found. The baseline that the report already has is
  # let through, whatever it is: the form sends it back, and it may have been deleted since.
  #
  def check_baseline
    id = action_name == "new" ? params[:baseline_id] : evm_report_params[:baseline_id]
    return if id.blank? || id.to_s == @evm_report&.baseline_id.to_s

    render_404 unless project_baseline(id)
  end

  # The status date of the form of a new report. A text that is not a date is left empty by the model,
  # and a date out of BASIS_DATE_RANGE is left empty here.
  #
  # @return [String, nil] nil when it is not given, not a text (a list, a hash) or out of the range
  def requested_status_date
    value = params[:status_date]
    date = ActiveModel::Type::Date.new.cast(value) if value.is_a?(String)
    value if date ? BASIS_DATE_RANGE.cover?(date) : value.is_a?(String)
  end

  # New report of the project of the URL (whatever project the form says), by the current user.
  # The form sends the unit of its values; without it, they are in the unit of the setting.
  # It is not saved.
  #
  # @return [ProjectEvmreport] new report
  def build_report
    evm_report = ProjectEvmreport.new(evm_unit: @cfg_param[:display_unit])
    evm_report.assign_attributes(evm_report_params)
    evm_report.project_id = @project.id
    stamp_creator(evm_report)
    evm_report
  end

  # Record the current user and time as the updater of the report.
  #
  # @param [ProjectEvmreport] evm_report report
  def stamp_updater(evm_report)
    evm_report.update_user_id = User.current.id
    evm_report.updated_on = Time.now.utc
  end

  # Record the current user and time as the creator (and updater) of the report.
  #
  # @param [ProjectEvmreport] evm_report new report
  def stamp_creator(evm_report)
    evm_report.created_on = Time.now.utc
    evm_report.author_id = User.current.id
    stamp_updater(evm_report)
  end

  # Save a new report and delete the other ones of its status date, both or neither.
  # The row of the project is locked meanwhile, so that two reports of one date
  # that are created at the same time do not both remain.
  #
  # @param [ProjectEvmreport] evm_report new report
  # @return [Boolean] whether it was saved
  def save_in_place_of_same_date(evm_report)
    ProjectEvmreport.transaction(requires_new: true) do
      Project.where(id: evm_report.project_id).lock.pick(:id)
      evm_report.save.tap { |saved| delete_same_date_reports(evm_report) if saved }
    end
  end

  # Delete the previous reports of the same status date.
  #
  # @param [ProjectEvmreport] evm_report saved report
  def delete_same_date_reports(evm_report)
    same_date_reports = ProjectEvmreport.where(project_id: evm_report.project_id,
                                               status_date: evm_report.status_date)
    same_date_reports.where.not(id: evm_report.id).delete_all
  end

  # Strong parameter
  #
  def evm_report_params
    fields = %i[baseline_id report_text status_date evm_unit] + ProjectEvmreport::EVM_VALUES
    params.expect(project_evmreport: fields)
  end

  # Get previous report and baseline: the baseline of the report (@evmbaseline)
  # and the latest report before its status date (@evm_report_prev, a new one
  # when there is none). A baseline of another project is left out, as a deleted one.
  #
  def previous_report_and_baseline_data
    @evmbaseline = Evmbaseline.find_by(id: @evm_report.baseline_id, project_id: @project.id)
    previous_report = ProjectEvmreport.list(@project.id).previous(@evm_report.status_date).first
    @evm_report_prev = previous_report || ProjectEvmreport.new
  end
end
