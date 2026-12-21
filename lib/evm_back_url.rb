# The page a page of this plugin was opened from ("back_url", as Redmine does).
#
# A link to another page can carry the path of the page it is on as the
# parameter back_url; the "Back" link of that page then goes there, and is
# named after it ("Back to Main"). Without back_url (a bookmark, an address typed
# in) the "Back" link goes where the page says.
#
# Only a path of this Redmine is accepted, so the parameter cannot send a
# person to another site.
module EvmBackUrl
  # The pages that a "Back" link is named after: [controller, action] => locale key.
  SCREEN_NAMES = {
    %w[evms index] => :label_nav_main,
    %w[evmversions index] => :label_nav_version,
    %w[evmassignees index] => :label_nav_assignee,
    %w[evmparentissues index] => :label_nav_parent_issue,
    %w[evmtrackers index] => :label_nav_tracker,
    %w[evmincompletes index] => :label_nav_incomplete,
    %w[evmoverruns index] => :label_nav_overrun,
    %w[evmexcludes index] => :label_nav_exclude,
    %w[evmparenthours index] => :label_nav_parent_hours,
    %w[evmbaselinediffdetails index] => :indicator_baseline_variance,
    %w[evmbaselines index] => :label_nav_baseline_history,
    %w[evmreports index] => :label_nav_report_list,
    %w[evmsettings edit] => :label_nav_evm_setting
  }.freeze

  # The longest path accepted
  MAX_LENGTH = 2000

  # How many pages back main_of looks for the main page
  MAX_CHAIN = 4

  module_function

  # The path given as back_url, if it can be used.
  #
  # @param [Object] value the parameter (anything can be sent)
  # @param [String, nil] relative_url_root the path Redmine is under ("/redmine"), if any
  # @return [String, nil] the path, nil when it is not a path of this Redmine
  def safe_path(value, relative_url_root = nil)
    return nil unless value.is_a?(String) && local_path?(value)

    root = relative_url_root.to_s
    return nil if root.present? && !value.match?(%r{\A#{Regexp.escape(root)}([/?#]|\z)})

    value
  end

  # Whether the text is a path (not an address of another site).
  #
  # @param [String] value text
  # @return [Boolean] true for a path that begins with one slash
  def local_path?(value)
    return false unless value.start_with?("/") && !value.start_with?("//")

    # A back slash and a control character can be read as another address
    value.length <= MAX_LENGTH && !value.match?(/[\\\x00-\x1f\x7f]/)
  end

  # The main page that a chain of pages began at: the path itself when it is the
  # main page, otherwise the main page it was opened from (its own back_url), and so on.
  # The baselines and the reports go back to it after saving, whatever they were opened from.
  #
  # @param [String, nil] path path of a page (the query may follow)
  # @param [String, nil] relative_url_root the path Redmine is under, if any
  # @param [Integer] depth how many pages back are looked at
  # @return [String, nil] path of the main page, nil when the chain did not begin at one
  def main_of(path, relative_url_root = nil, depth = MAX_CHAIN)
    return nil if path.blank? || depth.zero?
    return path if screen_name_key(path, relative_url_root) == :label_nav_main

    opened_from = Rack::Utils.parse_query(URI.parse(path).query)["back_url"]
    main_of(safe_path(opened_from, relative_url_root), relative_url_root, depth - 1)
  rescue URI::InvalidURIError
    nil
  end

  # The locale key of the name of the page a path is, if it is one of the pages
  # of the plugin that a "Back" link is named after.
  #
  # @param [String] path path of a page (the query may follow)
  # @param [String, nil] relative_url_root the path Redmine is under, if any
  # @return [Symbol, nil] locale key, nil for another page
  def screen_name_key(path, relative_url_root = nil)
    route = Rails.application.routes.recognize_path(URI.parse(path).path.delete_prefix(relative_url_root.to_s))
    SCREEN_NAMES[[route[:controller], route[:action]]]
  rescue URI::InvalidURIError, ActionController::RoutingError, ActionController::MethodNotAllowed
    nil
  end
end
