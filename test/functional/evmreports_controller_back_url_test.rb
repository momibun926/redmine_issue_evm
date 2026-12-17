require File.expand_path("evm_functional_test_helper", __dir__)

# The reports come back to the list after a change, and the list goes back to the main page the
# chain of pages began at (back_url), as the baselines do. The row that was saved is shown in the list.
class EvmreportsControllerBackUrlTest < Redmine::ControllerTest
  tests EvmreportsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
    @baseline = create_baseline("baseline", Time.utc(2026, 1, 1),
                                [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])
    @report = create_report(Date.new(2026, 1, 8), "report of the 8th")
  end

  # ---- after a change: the list, going back to the main page -------------------

  def test_create_from_the_main_page_goes_to_the_list_that_goes_back_to_it
    post :create, params: { project_id: @project.id, back_url: main_page,
                            project_evmreport: report_params(Date.new(2026, 1, 9)) }

    assert_redirected_to list_with_back_url(main_page)
    assert_equal ProjectEvmreport.find_by!(status_date: Date.new(2026, 1, 9)).id, flash[:evm_highlight_id]
  end

  def test_create_without_a_page_it_was_opened_from_goes_to_the_list
    post :create, params: { project_id: @project.id, project_evmreport: report_params(Date.new(2026, 1, 9)) }

    assert_redirected_to "/projects/#{@project.id}/evmreports"
  end

  def test_update_from_the_list_goes_to_the_list_that_goes_back_to_the_main_page
    patch :update, params: { project_id: @project.id, id: @report.id, back_url: list_opened_from_main,
                             project_evmreport: { report_text: "changed" } }

    assert_redirected_to list_with_back_url(main_page)
    assert_equal @report.id, flash[:evm_highlight_id]
  end

  def test_destroy_from_the_list_goes_to_the_list_that_goes_back_to_the_main_page
    delete :destroy, params: { project_id: @project.id, id: @report.id, back_url: list_opened_from_main }

    assert_redirected_to list_with_back_url(main_page)
    assert_nil flash[:evm_highlight_id]
  end

  def test_an_address_of_another_site_is_not_followed
    post :create, params: { project_id: @project.id, back_url: "https://example.com/evms",
                            project_evmreport: report_params(Date.new(2026, 1, 9)) }

    assert_redirected_to "/projects/#{@project.id}/evmreports"
  end

  # ---- the pages: the form keeps the page, the back link goes to it ------------

  def test_the_forms_of_new_and_edit_keep_the_page_they_were_opened_from
    { new: new_params, edit: { project_id: @project.id, id: @report.id } }.each do |action, params|
      get action, params: params.merge(back_url: main_page)

      assert_select "form input[type=hidden][name=back_url][value=?]", main_page, 1, action.to_s
    end
  end

  def test_new_goes_back_to_the_main_page_it_was_opened_from
    get :new, params: new_params.merge(back_url: main_page)

    assert_select "a.icon-arrow-narrow-left[href=?]", main_page
    assert_link_icon back_label(:label_nav_main), "arrow-narrow-left"
  end

  def test_show_goes_back_to_the_list_it_was_opened_from
    get :show, params: { project_id: @project.id, id: @report.id, back_url: list_opened_from_main }

    assert_select "input[name=back_url]", 0
    assert_select "a.icon-arrow-narrow-left[href=?]", list_opened_from_main
    assert_link_icon back_label(:label_nav_report_list), "arrow-narrow-left"
  end

  # ---- the list -------------------------------------------------------------------

  def test_the_links_of_the_list_come_back_to_it
    get :index, params: { project_id: @project.id, back_url: main_page }

    assert_equal main_page, css_select("a.icon-projects").first["href"]
    ["td.buttons a.icon-zoom-in", "td.buttons a.icon-edit", "td.buttons a.icon-del"].each do |css|
      back = Rack::Utils.parse_query(URI.parse(css_select(css).first["href"]).query)["back_url"]
      assert_match(%r{\A/projects/[^/?]+/evmreports\?.*back_url=}, back, css)
    end
  end

  def test_the_row_that_was_saved_is_shown
    other = create_report(Date.new(2026, 1, 2), "report of the 2nd")

    get :index, params: { project_id: @project.id }, flash: { evm_highlight_id: other.id }

    assert_select "tr.baseline.evm-highlight", 1
    assert_select "tr.evm-highlight td.status_date", text: I18n.l(Date.new(2026, 1, 2))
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
    "/projects/#{@project.to_param}/evmreports?back_url=#{CGI.escape(main_page)}"
  end

  # Where a change goes: the list, with the page that its "Back" goes to
  def list_with_back_url(path)
    "/projects/#{@project.id}/evmreports?back_url=#{CGI.escape(path)}"
  end

  def create_report(status_date, text)
    ProjectEvmreport.create!(project_id: @project.id, status_date: status_date, report_text: text,
                             baseline_id: @baseline.id, evm_bac: 1.0, author_id: 3, create_user_id: 3,
                             update_user_id: 3, created_on: Time.utc(2026, 1, 9), updated_on: Time.utc(2026, 1, 9))
  end

  # Values of the main page's report link (hours); working_hours 8h per day
  def new_params
    { project_id: @project.id, baseline_id: @baseline.id, status_date: "2026-01-08", working_hours: 8,
      bac: 60, pv: 32, ev: 20, ac: 16, sv: -12, cv: 4 }
  end

  def report_params(status_date)
    { baseline_id: @baseline.id, status_date: status_date, report_text: "new text",
      evm_bac: 7.5, evm_pv: 4.0, evm_ev: 2.5, evm_ac: 2.0, evm_sv: -1.5, evm_cv: 0.5 }
  end
end
