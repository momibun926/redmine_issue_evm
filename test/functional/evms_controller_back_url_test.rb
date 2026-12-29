require File.expand_path("evm_functional_test_helper", __dir__)

# The links from the main page to the other pages carry the main page as back_url, so that the
# "Back" link of those pages comes back to it as it was (the basis date and the baseline).
class EvmsControllerBackUrlTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_every_link_to_another_page_carries_the_main_page
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    # The explanation opens a dialog of this page (data-evm-dialog-open), it goes to no other page.
    links = css_select(".evm-links a, .evm-card-links a, .evm-risk a, .evm-page-actions a:not([data-evm-dialog-open])")
    # the excluded issues, the four rows of the lists of the issues, the four breakdowns, the report
    # (a button and the list), the setting, a new baseline and the baselines
    assert_operator links.size, :>=, 14
    links.each { |link| assert_match main_page, back_url_of(link), link["href"] }
  end

  def test_the_link_to_the_variance_carries_the_options_and_the_main_page
    baseline = create_baseline("latest", Time.utc(2026, 1, 3),
                               [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 30.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", evmbaseline_id: baseline.id }

    # every change leads to the same page
    query = query_of(css_select("a.evm-variance-link").pluck("href").uniq.sole)
    assert_equal ["2026-01-08", baseline.id.to_s], query.values_at("basis_date", "baseline_id")
    assert_match main_page, query["back_url"]
  end

  private

  # The main page of the requests above, as the path it is opened with
  def main_page
    %r{\A/projects/[^/?]+/evms\?.*basis_date=2026-01-08}
  end

  def query_of(link)
    Rack::Utils.parse_query(URI.parse(link.is_a?(String) ? link : link["href"]).query)
  end

  def back_url_of(link)
    query_of(link)["back_url"]
  end
end
