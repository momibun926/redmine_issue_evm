# How EvmreportsController saves a new report in place of the one of its status date, with the
# files of the previous report that its text uses. For a controller with @project.
module EvmReportStorage
  private

  # Save a new report and delete the other ones of its status date, both or neither.
  # The row of the project is locked meanwhile, so that two reports of one date
  # that are created at the same time do not both remain.
  #
  # @param [ProjectEvmreport] evm_report new report
  # @return [Boolean] whether it was saved
  def save_in_place_of_same_date(evm_report)
    ProjectEvmreport.transaction(requires_new: true) do
      Project.where(id: evm_report.project_id).lock.pick(:id)
      evm_report.save.tap do |saved|
        next unless saved

        # the images of the text taken over from the previous report
        evm_report.copy_used_attachments_from(previous_report_of(evm_report.status_date))
        delete_same_date_reports(evm_report)
      end
    end
  end

  # Delete the previous reports of the same status date.
  #
  # @param [ProjectEvmreport] evm_report saved report
  def delete_same_date_reports(evm_report)
    same_date_reports = ProjectEvmreport.where(project_id: evm_report.project_id,
                                               status_date: evm_report.status_date)
    # destroy, not delete_all: each report deletes its attached files.
    same_date_reports.where.not(id: evm_report.id).destroy_all
  end

  # The latest report of the project before a status date.
  #
  # @param [Date, nil] status_date status date
  # @return [ProjectEvmreport, nil]
  def previous_report_of(status_date)
    ProjectEvmreport.list(@project.id).previous(status_date).first
  end

  # The report whose files the preview shows: the one being edited, or for a new one the
  # previous report, whose text the form starts with.
  #
  # @return [ProjectEvmreport, nil]
  def preview_attachment_source
    return ProjectEvmreport.find_by(id: params[:id], project_id: @project.id) if params[:id].present?

    previous_report_of(ProjectEvmreport.new(status_date: requested_status_date).status_date)
  end
end
