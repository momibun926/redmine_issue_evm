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

  # A PNG of 40x20 pixels in one color, pasted into the text box as from the clipboard
  PASTE_IMAGE = <<~JS.freeze
    const canvas = document.createElement("canvas")
    canvas.width = 40
    canvas.height = 20
    canvas.getContext("2d").fillRect(0, 0, 40, 20)
    const textarea = document.getElementById(arguments[0])
    const done = arguments[arguments.length - 1]
    canvas.toBlob((blob) => {
      const data = new DataTransfer()
      data.items.add(new File([blob], "image.png", { type: "image/png" }))
      textarea.focus()
      textarea.dispatchEvent(new ClipboardEvent("paste", { clipboardData: data, bubbles: true }))
      done()
    })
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

  # The pasting of Redmine works on these pages: the file is uploaded, the markup is put into
  # the text, and the page of the record shows the image.
  test "a pasted image is shown in the preview and in a report and a baseline" do
    with_settings text_formatting: "textile" do
      set_tmp_attachments_directory
      open_page "evmreports/new?baseline_id=#{@baseline.id}&status_date=#{BASIS_DATE}"
      paste_image_and_save "project_evmreport_report_text", I18n.t(:button_create)
      open_page "evmreports/#{ProjectEvmreport.last.id}"
      assert_image_loaded

      open_page "evmbaselines/#{@baseline.id}/edit"
      paste_image_and_save "evmbaseline_description", I18n.t(:button_save)
      open_page "evmbaselines/#{@baseline.id}"
      assert_image_loaded

      # the preview of the saved image
      open_page "evmbaselines/#{@baseline.id}/edit"
      find("a.tab-preview").click
      assert_image_loaded
    end
    assert_empty javascript_errors
  end

  private

  def paste_image_and_save(textarea, button)
    evaluate_async_script(PASTE_IMAGE, textarea)
    assert_field textarea, with: /clipboard-\d{12}-\w+\.png/
    assert_selector ".attachments_fields input[name$='[token]']", visible: false
    click_button button
    assert_selector "#flash_notice"
  end

  # The image of the text is loaded, as wide as the pasted one
  def assert_image_loaded
    assert_selector ".wiki img"
    width = nil
    50.times do
      width = evaluate_script("document.querySelector('.wiki img').naturalWidth")
      break if width == 40

      sleep 0.1
    end
    assert_equal 40, width
  end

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
