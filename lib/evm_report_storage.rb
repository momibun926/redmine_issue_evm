# How EvmreportsController saves a new report in place of the one of its status date, with the
# files of the replaced and the previous
# reports that its text uses. For a controller with @project.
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

        # the images of the text, taken over before the reports of the date are deleted
        attachment_sources(evm_report.status_date, except: evm_report.id).
          each { |source| evm_report.copy_used_attachments_from(source) }
        delete_same_date_reports(evm_report)
      end
    end
  end

  # Delete the previous reports of the same status date.
  #
  # @param [ProjectEvmreport] evm_report saved report
  def delete_same_date_reports(evm_report)
    # destroy, not delete_all: each report deletes its attached files.
    same_date_reports(evm_report.status_date).where.not(id: evm_report.id).destroy_all
  end

  # The reports of the project of a status date.
  #
  # @param [Date, nil] status_date status date
  # @return [ActiveRecord::Relation<ProjectEvmreport>]
  def same_date_reports(status_date)
    ProjectEvmreport.where(project_id: @project.id, status_date: status_date)
  end

  # The reports whose files the text of a new report can use: the ones of its status date, which
  # it replaces (the latest first, so that their files win), and the previous one.
  #
  # @param [Date, nil] status_date status date of the new report
  # @param [Integer, nil] except id of the new report itself
  # @return [Array<ProjectEvmreport>]
  def attachment_sources(status_date, except: nil)
    replaced = same_date_reports(status_date).where.not(id: except).reorder(created_on: :desc, id: :desc).to_a
    [*replaced, previous_report_of(status_date)].compact
  end

  # The latest report of the project before a status date.
  #
  # @param [Date, nil] status_date status date
  # @return [ProjectEvmreport, nil]
  def previous_report_of(status_date)
    ProjectEvmreport.list(@project.id).previous(status_date).first
  end

  # The reports whose files the preview shows: the one being edited, or for a new one those
  # whose files it can take over.
  #
  # @return [Array<ProjectEvmreport>]
  def preview_attachment_sources
    return ProjectEvmreport.where(id: preview_record_id, project_id: @project.id).to_a if params[:id].present?

    attachment_sources(ProjectEvmreport.new(status_date: requested_status_date).status_date)
  end
end
