# The preview of the text of a baseline or a report. The preview of Redmine shows only the
# files that were uploaded just now: this one shows those that are already saved, too.
# The controller defines preview_attachment_source, the record whose files the text can use.
module EvmAttachmentPreview
  # Preview of the text in the text formatting of Redmine
  #
  def preview
    find_attachments
    source = preview_attachment_source
    @attachments += source.attachments.to_a if source
    @text = params[:text].to_s
    render partial: "common/preview"
  end
end
