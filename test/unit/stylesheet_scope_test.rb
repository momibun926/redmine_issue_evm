require File.expand_path("../test_helper", __dir__)

# The plugin's stylesheet is loaded on every page of Redmine, so a rule on a
# bare element or a generic class would change the look of Redmine itself.
class StylesheetScopeTest < ActiveSupport::TestCase
  BARE_ELEMENT = /(?:h[1-6]|body|html|input|select|textarea|table|td|th|a|p|ul|li|label)(?![\w.#-])/
  BARE_OR_PAGE_WIDE = /\A(?:#{BARE_ELEMENT}|\.field_with_errors|#wrapper)/
  STYLESHEET = File.expand_path("../../assets/stylesheets/issue_evm.css", __dir__)

  def test_the_rules_for_the_plugin_pages_are_scoped_to_the_wrapper
    css = File.read(STYLESHEET)

    assert_match(/^\.evm-page h4 \{/, css)
    assert_match(/^\.evm-page \.field_with_errors \{/, css)
    assert_match(/^\.evm-page input\[readonly\]/, css)
  end

  # It has a rule for the whole document (@page), so only the main page may load it
  def test_the_style_for_the_print_is_loaded_on_the_main_page_only
    files = Dir[File.expand_path("../../{app,lib}/**/*.{erb,rb}", __dir__)]
    views = files.select { |file| File.read(file).include?("evm_main_print") }

    assert views.sole.end_with?("app/views/evms/index.html.erb")
  end

  def test_no_rule_starts_with_a_bare_element_or_a_page_wide_selector
    selectors = File.read(STYLESHEET).gsub(%r{/\*.*?\*/}m, "").scan(/^([^\s@}][^{]*)\{/).flatten.flat_map { |s| s.split(",") }
    assert_not_empty selectors

    unscoped = selectors.map(&:strip).grep(BARE_OR_PAGE_WIDE)
    assert_empty unscoped, "rules that reach the pages of Redmine itself"
  end
end
