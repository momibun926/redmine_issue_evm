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
end
