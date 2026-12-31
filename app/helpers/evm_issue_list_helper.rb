# The issue lists of the pages of the plugin.
# CommonHelper includes it, so every page of the plugin has it.
#
module EvmIssueListHelper
  # The columns of the issue lists, from the left (the classes evm-col-* of the stylesheet give their widths).
  ISSUE_LIST_COLUMNS = %w[checkbox id project parent-mark parent-issue version subject assignee status
                          start-date due-date estimated-hours ev ac buttons].freeze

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

  # The mark of a parent issue in the list: a warning when it holds estimated
  # time of its own, as the warning of the main page.
  #
  # @param [Issue] issue issue
  # @return [String, nil] html, nil for an issue without children
  def evm_parent_mark(issue)
    return if issue.leaf?
    return tag.span(l(:label_parent_mark), class: "evm-badge-parent") unless issue.estimated_hours.to_f.positive?

    tag.span(safe_join([sprite_icon("warning"), l(:label_parent_mark_with_hours)]), class: "evm-badge-parent-hours")
  end

  # A cell that shows its text on one line, cut with "..." where it does not
  # fit in the column. The whole text is the tooltip of the cell.
  #
  # @param [Object, nil] value what the cell shows (with to_s)
  # @param [Hash] options attributes of the cell (class)
  # @return [String] html
  def evm_ellipsis_cell(value, options = {})
    text = value.to_s
    tag.td(text, class: ["evm-ellipsis", options[:class]], title: text.presence)
  end
end
