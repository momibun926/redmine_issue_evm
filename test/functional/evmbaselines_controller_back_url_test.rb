require File.expand_path("evm_functional_test_helper", __dir__)

# The baselines come back to the list after a change, and the list goes back to the main page
# the chain of pages began at (back_url), whatever the baseline was opened from. The row that
# was saved is shown in the list.
class EvmbaselinesControllerBackUrlTest < Redmine::ControllerTest
  tests EvmbaselinesController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    @baseline = create_baseline("latest baseline", Time.utc(2026, 1, 3),
                                [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])
  end

  # ---- after a change: the list, going back to the main page -------------------

  def test_create_from_the_main_page_goes_to_the_list_that_goes_back_to_it
    post :create, params: { project_id: @project.id, back_url: main_page,
                            evmbaseline: { subject: "new baseline", based_on: "2026-01-08" } }

    assert_redirected_to list_with_back_url(main_page)
    assert_equal Evmbaseline.find_by!(subject: "new baseline").id, flash[:evm_highlight_id]
  end

  def test_create_from_the_difference_goes_to_the_list_that_goes_back_to_the_main_page
    difference = "/projects/#{@project.to_param}/evmbaselinediffdetails?baseline_id=#{@baseline.id}" \
                 "&back_url=#{CGI.escape(main_page)}"

    post :create, params: { project_id: @project.id, back_url: difference,
                            evmbaseline: { subject: "new baseline", based_on: "2026-01-08" } }

    assert_redirected_to list_with_back_url(main_page)
  end

  def test_create_without_a_page_it_was_opened_from_goes_to_the_list
    post :create, params: { project_id: @project.id, evmbaseline: { subject: "new baseline", based_on: "2026-01-08" } }

    assert_redirected_to "/projects/#{@project.id}/evmbaselines"
  end

  def test_update_from_the_list_goes_to_the_list_that_goes_back_to_the_main_page
    patch :update, params: { project_id: @project.id, id: @baseline.id, back_url: list_opened_from_main,
                             evmbaseline: { subject: "renamed" } }

    assert_redirected_to list_with_back_url(main_page)
    assert_equal @baseline.id, flash[:evm_highlight_id]
  end

  def test_destroy_from_the_list_goes_to_the_list_that_goes_back_to_the_main_page
    delete :destroy, params: { project_id: @project.id, id: @baseline.id, back_url: list_opened_from_main }

    assert_redirected_to list_with_back_url(main_page)
    assert_nil flash[:evm_highlight_id]
  end

  def test_an_address_of_another_site_is_not_followed
    post :create, params: { project_id: @project.id, back_url: "https://example.com/evms",
                            evmbaseline: { subject: "new baseline", based_on: "2026-01-08" } }

    assert_redirected_to "/projects/#{@project.id}/evmbaselines"
  end

  # ---- the pages: the form keeps the page, the back link goes to it ------------

  def test_the_forms_of_new_and_edit_keep_the_page_they_were_opened_from
    [{ action: :new }, { action: :edit, id: @baseline.id }].each do |action|
      get action[:action], params: { project_id: @project.id, back_url: main_page }.merge(action.except(:action))

      assert_select "form input[type=hidden][name=back_url][value=?]", main_page, 1, action.to_s
    end
  end

  def test_the_form_of_show_has_no_back_url_to_send
    get :show, params: { project_id: @project.id, id: @baseline.id, back_url: list_opened_from_main }

    assert_select "input[name=back_url]", 0
    assert_select "a.icon-arrow-narrow-left[href=?]", list_opened_from_main
    assert_link_icon back_label(:label_nav_baseline_history), "arrow-narrow-left"
  end

  def test_new_goes_back_to_the_difference_it_was_opened_from
    difference = "/projects/#{@project.to_param}/evmbaselinediffdetails?baseline_id=#{@baseline.id}"

    get :new, params: { project_id: @project.id, back_url: difference }

    assert_select "a.icon-arrow-narrow-left[href=?]", difference
    assert_link_icon back_label(:indicator_baseline_variance), "arrow-narrow-left"
  end

  # ---- the list -------------------------------------------------------------------

  def test_the_links_of_the_list_come_back_to_it
    get :index, params: { project_id: @project.id, back_url: main_page }

    here = css_select("a.icon-projects").first
    assert_equal main_page, here["href"]
    ["a.icon-add", "td.buttons a.icon-zoom-in", "td.buttons a.icon-edit", "td.buttons a.icon-del"].each do |css|
      back = Rack::Utils.parse_query(URI.parse(css_select(css).first["href"]).query)["back_url"]
      assert_match(%r{\A/projects/[^/?]+/evmbaselines\?.*back_url=}, back, css)
    end
  end

  def test_the_row_that_was_saved_is_shown
    other = create_baseline("older baseline", Time.utc(2026, 1, 1), [])

    get :index, params: { project_id: @project.id }, flash: { evm_highlight_id: other.id }

    assert_select "tr.baseline.evm-highlight", 1
    assert_select "tr.baseline.evm-highlight td.subject", text: "older baseline"
  end

  def test_no_row_is_shown_as_saved_when_nothing_was_saved
    get :index, params: { project_id: @project.id }

    assert_select "tr.evm-highlight", 0
  end

  private

  def main_page
    "/projects/#{@project.to_param}/evms?basis_date=2026-01-20"
  end

  # The list, as it is opened from the main page
  def list_opened_from_main
    "/projects/#{@project.to_param}/evmbaselines?back_url=#{CGI.escape(main_page)}"
  end

  # Where a change goes: the list, with the page that its "Back" goes to
  def list_with_back_url(path)
    "/projects/#{@project.id}/evmbaselines?back_url=#{CGI.escape(path)}"
  end
end
