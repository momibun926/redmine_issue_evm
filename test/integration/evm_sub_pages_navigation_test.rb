require File.expand_path("../functional/evm_functional_test_helper", __dir__)

# The top right and the "Back" links of the sub pages: the way back to the
# main page (with the basis date and the baseline), the switch between the
# breakdown pages, and links that carry the view options only.
class EvmSubPagesNavigationTest < Redmine::IntegrationTest
  include EvmFunctionalTestSupport

  def setup
    @project = create_evm_scenario_project
    Role.find(1).add_permission!(*EvmFunctionalTestSupport::PLUGIN_PERMISSIONS)
    create_evm_setting
    log_user("jsmith", "jsmith")
  end

  def test_a_page_to_look_into_a_delay_has_the_main_page_and_the_six_pages_to_switch_between
    get "/projects/#{@project.id}/evmversions", params: { basis_date: "2026-01-08" }

    assert_response :success
    assert_select "div.contextual a", 7
    assert_select "div.contextual a[href=?]", "/projects/#{@project.to_param}/evms?basis_date=2026-01-08"
    assert_select "div.contextual a.evm-current[aria-current=page][href^=?]", "/projects/#{@project.to_param}/evmversions"
    assert_select "div.contextual a[href^=?]", "/projects/#{@project.to_param}/evmtrackers?basis_date=2026-01-08"
    assert_select "div.contextual a[href^=?]", "/projects/#{@project.to_param}/evmincompletes?basis_date=2026-01-08"
    assert_select "div.contextual a[href^=?]", "/projects/#{@project.to_param}/evmoverruns?basis_date=2026-01-08"
  end

  def test_the_incomplete_issues_are_one_of_the_pages_to_switch_between
    get "/projects/#{@project.id}/evmincompletes", params: { basis_date: "2026-01-08" }

    assert_response :success
    assert_select "div.contextual a", 7
    assert_select "div.contextual a.evm-current[aria-current=page][href^=?]", "/projects/#{@project.to_param}/evmincompletes"
    assert_select "div.contextual a[href^=?]", "/projects/#{@project.to_param}/evmversions?basis_date=2026-01-08"
  end

  def test_the_switch_carries_the_basis_date_of_the_page_and_the_page_the_chain_was_opened_from
    get "/projects/#{@project.id}/evmversions", params: { basis_date: "2026-01-08", back_url: main_page_of(20) }

    %w[icon-user icon-evm-tracker icon-evm-incomplete].each do |icon|
      query = Rack::Utils.parse_query(URI.parse(css_select("div.contextual a.#{icon}").first["href"]).query)
      assert_equal "2026-01-08", query["basis_date"], icon
      assert_equal main_page_of(20), query["back_url"], icon
    end
  end

  def test_the_fixed_main_link_and_back_go_to_the_main_page_the_chain_was_opened_from_as_it_was
    get "/projects/#{@project.id}/evmversions", params: { basis_date: "2026-01-08", back_url: main_page_of(20) }

    assert_select "div.contextual a.icon-projects[href=?]", main_page_of(20)
    assert_select "a.icon-arrow-narrow-left[href=?]", main_page_of(20)
  end

  def test_the_fixed_main_link_carries_the_options_of_the_page_when_it_was_not_opened_from_the_main_page
    get "/projects/#{@project.id}/evmversions",
        params: { basis_date: "2026-01-08", back_url: "/projects/#{@project.to_param}/evmbaselines" }

    assert_select "div.contextual a.icon-projects[href=?]", "/projects/#{@project.to_param}/evms?basis_date=2026-01-08"
  end

  def test_applying_and_clearing_the_options_keep_the_page_the_chain_was_opened_from
    get "/projects/#{@project.id}/evmversions", params: { basis_date: "2026-01-08", back_url: main_page_of(20) }

    assert_select "form#query_form input[type=hidden][name=back_url][value=?]", main_page_of(20)
    assert_select "a[data-evm-clear][href*=?]", "back_url="
  end

  def test_the_options_form_has_no_back_url_when_the_page_was_not_opened_from_another
    get "/projects/#{@project.id}/evmversions", params: { basis_date: "2026-01-08" }

    assert_select "form#query_form input[name=back_url]", 0
  end

  def test_the_excluded_issues_have_no_links_at_the_top_right
    get "/projects/#{@project.id}/evmexcludes", params: { basis_date: "2026-01-08" }

    assert_response :success
    assert_select "div.contextual", 0
  end

  def test_the_links_carry_the_view_options_only
    get "/projects/#{@project.id}/evms", params: { basis_date: "2026-01-08" }

    hrefs = css_select(".evm-section-status .evm-links a").pluck("href")
    assert_not_empty hrefs
    hrefs.each do |href|
      assert_no_match(/limit_|caution_|working_hours|etc_method|color_scheme|[?&]id=/, href)
    end
  end

  def test_the_excluded_issues_go_back_to_the_main_page
    get "/projects/#{@project.id}/evmexcludes", params: { basis_date: "2026-01-08" }

    assert_select "a.icon-arrow-narrow-left[href=?]", "/projects/#{@project.to_param}/evms?basis_date=2026-01-08"
  end

  def test_the_details_of_the_variance_go_back_to_the_main_page_with_the_baseline
    baseline = create_baseline("latest", Time.utc(2026, 1, 3),
                               [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 30.0]])

    get "/projects/#{@project.id}/evmbaselinediffdetails", params: { basis_date: "2026-01-08", baseline_id: baseline.id }

    assert_select "a.icon-arrow-narrow-left[href=?]",
                  "/projects/#{@project.to_param}/evms?basis_date=2026-01-08&evmbaseline_id=#{baseline.id}"
  end

  def test_the_setting_goes_back_to_the_main_page
    get "/projects/#{@project.id}/evmsettings/1/edit"

    assert_select "a.icon-arrow-narrow-left[href=?]", "/projects/#{@project.to_param}/evms"
  end

  def test_the_baselines_and_the_reports_go_back_to_their_lists
    baseline = create_baseline("latest", Time.utc(2026, 1, 3),
                               [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 30.0]])

    get "/projects/#{@project.id}/evmbaselines/#{baseline.id}"
    assert_select "a.icon-arrow-narrow-left[href=?]", "/projects/#{@project.to_param}/evmbaselines"

    get "/projects/#{@project.id}/evmbaselines"
    assert_select "div.contextual a.icon-projects[href=?]", "/projects/#{@project.to_param}/evms"
    assert_select "div.contextual a.icon-add[href^=?]", "/projects/#{@project.to_param}/evmbaselines/new?back_url="
  end

  def test_the_breakdown_pages_go_back_to_the_main_page
    %w[evmversions evmassignees evmparentissues evmtrackers].each do |page|
      get "/projects/#{@project.id}/#{page}", params: { basis_date: "2026-01-08" }

      assert_select "a.icon-arrow-narrow-left[href=?]",
                    "/projects/#{@project.to_param}/evms?basis_date=2026-01-08", 1, page
    end
  end

  def test_the_lists_of_the_reports_and_the_baselines_go_back_to_the_main_page
    %w[evmreports evmbaselines].each do |page|
      get "/projects/#{@project.id}/#{page}"

      assert_select "a.icon-arrow-narrow-left[href=?]", "/projects/#{@project.to_param}/evms", 1, page
    end
  end

  private

  # The main page with a basis date of January 2026, as the page that a chain of pages is opened from
  def main_page_of(day)
    "/projects/#{@project.to_param}/evms?basis_date=2026-01-#{day}"
  end
end
