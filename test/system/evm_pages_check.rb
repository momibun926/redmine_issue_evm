# A simple check of the pages in a real browser (headless Chrome): each page opens without an
# error of JavaScript, the charts are drawn, and the few things that only the browser does work.
# The values of the pages are left to the other tests.
#
# The name does not end in _test.rb, so that running all the tests does not need a browser.
# Run it from the Redmine folder:
#
#   bin/rails test plugins/redmine_issue_evm/test/system/evm_pages_check.rb
require File.expand_path("../../../../test/application_system_test_case", __dir__)
require File.expand_path("../functional/evm_functional_test_helper", __dir__)

class EvmPagesCheck < ApplicationSystemTestCase
  include EvmFunctionalTestSupport

  driven_by :selenium, using: :headless_chrome, screen_size: [1280, 900] do |options|
    options.add_argument "--no-sandbox"
    options.add_option "goog:loggingPrefs", { browser: "ALL" }
    # As in ApplicationSystemTestCase of Redmine: the warning of Chrome about the password of
    # the test user would take the clicks.
    options.add_preference "profile.password_manager_leak_detection", false
    options.add_preference "profile.password_manager_enabled", false
    options.add_preference "credentials_enable_service", false
  end

  BASIS_DATE = "2026-01-16".freeze

  # Whether each visible chart of the page has something drawn on its canvas.
  DRAWN_CHARTS = <<~JS.freeze
    return Array.from(document.querySelectorAll('[data-controller="evm-chart"] canvas'))
      .filter((canvas) => canvas.offsetParent !== null)
      .map((canvas) => canvas.width > 0 && canvas.height > 0 &&
        canvas.getContext("2d").getImageData(0, 0, canvas.width, canvas.height).data.some((v) => v !== 0))
  JS

  setup do
    @project = create_evm_scenario_project
    Role.find(1).add_permission!(*PLUGIN_PERMISSIONS)
    @parent = create_parent_with_child("Cook the recipes", nil)
    @baseline = create_baseline("First plan", Time.utc(2026, 1, 2),
                                [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40]])
    create_evm_setting
    log_user("jsmith", "jsmith")
    javascript_errors # the log of the browser is shared by the tests: start with an empty one
  end

  test "the main page draws its charts and opens the explanation and the options" do
    open_page "evms"
    assert_charts_drawn
    find("label[for='TAB-02']").click
    assert_charts_drawn

    find("a[data-evm-dialog-open]").click
    assert_selector "dialog#evm-explanation[open]"
    find("button[data-evm-dialog-close]").click
    assert_no_selector "dialog#evm-explanation[open]"

    find("fieldset#options legend").click
    fill_in "basis_date", with: Date.new(2026, 1, 9)
    find("a[data-evm-apply]").click
    assert_current_path(/basis_date=2026-01-09/)
    assert_charts_drawn
    assert_no_javascript_errors
  end

  test "the breakdown pages draw their charts" do
    { "evmversions" => [:selected_version_id, @issue1.fixed_version_id],
      "evmassignees" => [:selected_assignee_id, 2],
      "evmparentissues" => [:selected_parent_issue_id, @parent.id],
      "evmtrackers" => [:selected_tracker_id, 1] }.each do |page_name, (param, id)|
      open_page page_name, param => [id], :display_chart => true
      assert_charts_drawn
      assert_no_javascript_errors
    end
  end

  test "the other pages open without errors" do
    ["evmbaselines", "evmbaselines/new", "evmbaselines/#{@baseline.id}", "evmbaselinediffdetails?baseline_id=#{@baseline.id}",
     "evmexcludes", "evmincompletes", "evmoverruns", "evmparenthours", "evmreports", "evmreports/new",
     "evmsettings/#{@project.id}/edit"].each do |page_name|
      open_page page_name
      assert_no_selector "#errorExplanation"
      assert_no_javascript_errors
    end
  end

  private

  def open_page(page_name, params = {})
    path, query = page_name.split("?")
    query = [query, { basis_date: BASIS_DATE, **params }.to_query].compact.join("&")
    visit "/projects/#{@project.identifier}/#{path}?#{query}"
    assert_selector "#content h2"
  end

  # The script of the charts loads Chart.js after the page, so this waits for the drawing.
  def assert_charts_drawn
    drawn = []
    Timeout.timeout(Capybara.default_max_wait_time) do
      sleep 0.1 until (drawn = page.execute_script(DRAWN_CHARTS)).any? && drawn.all?
    end
  rescue Timeout::Error
    flunk "a chart is not drawn on #{current_url}: #{drawn.inspect}"
  end

  # Errors of the console of the browser: exceptions of the scripts and files that are not found.
  def assert_no_javascript_errors
    assert_empty javascript_errors, "errors on #{current_url}"
  end

  # The errors logged since the last call.
  def javascript_errors
    page.driver.browser.logs.get(:browser).select { |entry| entry.level == "SEVERE" }.map(&:message)
  end
end
