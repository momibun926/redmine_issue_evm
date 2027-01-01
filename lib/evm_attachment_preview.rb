# The preview of the text of a baseline or a report. The preview of Redmine shows only the
# files that were uploaded just now: this one shows those that are already saved, too.
# The controller defines preview_attachment_sources, the records whose files the text can use.
module EvmAttachmentPreview
  # Preview of the text in the text formatting of Redmine
  #
  def preview
    find_attachments
    @attachments += preview_attachment_sources.flat_map { |source| source.attachments.to_a }
    @text = params[:text].to_s
    render partial: "common/preview"
  end

  private

  # The id of the record of the preview. It comes from the query, so it can be a list or a
  # hash, which would find records that the request does not name: only a single value counts.
  #
  # @return [String, nil]
  def preview_record_id
    params[:id] if params[:id].is_a?(String)
  end
end
