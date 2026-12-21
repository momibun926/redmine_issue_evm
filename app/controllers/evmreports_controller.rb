# Evm Reports controller.
# This controller provides the report pages: the reports of the EVM of the
# project on a status date (one for each date), written from the main page.
#
class EvmreportsController < BaseevmController
  # menu
  menu_item :issuevm
  # Permission: view_project_evmreports (init.rb)
  before_action :authorize
  # The report of the project in the URL: one of another project is not found
  before_action :find_report, only: %i[show edit update destroy]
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

  # Form of a new report, with the EVM values the main page hands over and the
  # text of the previous report
  #
  def new
    @evm_report = ProjectEvmreport.new
    @evm_report.project_id = @project.id
    @evm_report.baseline_id = params[:baseline_id]
    @evm_report.status_date = params[:status_date]
    assign_evm_values_in_days(@evm_report)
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
    # Save
    if @evm_report.save
      delete_same_date_reports(@evm_report)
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
    @evm_report.assign_attributes(evm_report_params)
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

  # EVM values of a report (attribute) and the request parameter holding it (hours)
  EVM_REPORT_VALUES = { evm_bac: :bac,
                        evm_pv: :pv,
                        evm_ev: :ev,
                        evm_ac: :ac,
                        evm_sv: :sv,
                        evm_cv: :cv }.freeze
  private_constant :EVM_REPORT_VALUES

  # Set the EVM values of the request (hours) to the report, in days of working hours.
  #
  # @param [ProjectEvmreport] evm_report new report
  def assign_evm_values_in_days(evm_report)
    EVM_REPORT_VALUES.each do |attribute, param|
      evm_report[attribute] = params[param].to_f.fdiv(params[:working_hours].to_f).round(1)
    end
  end

  # New report of the project of the URL (whatever project the form says), by the current user.
  # It is not saved.
  #
  # @return [ProjectEvmreport] new report
  def build_report
    evm_report = ProjectEvmreport.new(evm_report_params)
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
    evm_report.create_user_id = User.current.id
    evm_report.created_on = Time.now.utc
    stamp_updater(evm_report)
    evm_report.author_id = User.current.id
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
    params.expect(project_evmreport: [:baseline_id, :report_text, :status_date, *EVM_REPORT_VALUES.keys])
  end

  # Get previous report and baseline: the baseline of the report (@evmbaseline)
  # and the latest report before its status date (@evm_report_prev, a new one
  # when there is none).
  #
  def previous_report_and_baseline_data
    @evmbaseline = Evmbaseline.where(id: @evm_report.baseline_id).first
    previous_report = ProjectEvmreport.list(@project.id).previous(@evm_report.status_date).first
    @evm_report_prev = previous_report || ProjectEvmreport.new
  end
end
