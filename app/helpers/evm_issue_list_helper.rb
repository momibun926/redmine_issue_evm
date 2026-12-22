# The issue lists of the pages of the plugin.
# CommonHelper includes it, so every page of the plugin has it.
#
module EvmIssueListHelper
  # The form around the issue lists of a page, so that the issues are selected and
  # updated as in the issue list of Redmine: the context menu of Redmine (right
  # click, or the button at the end of a row) opens on the issues selected in any
  # list of the page, and comes back to this page (back_url) after the update.
  #
  # @return [String] html
  def evm_issue_list_form(&)
    context_menu
    form_tag({}, data: { cm_url: issues_context_menu_path }) do
      hidden_field_tag("back_url", url_for(params: request.query_parameters), id: nil) + capture(&)
    end
  end
end
