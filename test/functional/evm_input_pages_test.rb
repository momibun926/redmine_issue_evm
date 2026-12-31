require File.expand_path("evm_functional_test_helper", __dir__)

# The input pages in the boxes of Redmine (box tabular), as the pages of the
# baselines: the common setting, the report and the baseline. The report page has no id
# twice (its table of the values had the same id in every cell).
class EvmsettingsInputPageTest < Redmine::ControllerTest
  tests EvmsettingsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
  end

  def test_the_setting_is_in_boxes_of_redmine
    get :new, params: { project_id: @project.id }

    assert_response :success
    assert_select "form fieldset.box.tabular", 4
    assert_select "form fieldset.box table.evm-judgement-table"
    assert_select "form fieldset.box.tabular p > label[for=evmsetting_basis_hours]"
    assert_select "form fieldset.box.tabular p label.inline[for=evmsetting_etc_method_method1]"
  end

  # The empty thresholds show their defaults (a placeholder that is not a string was read as
  # a key of a translation and shown as "0").
  def test_the_empty_thresholds_show_the_defaults
    get :new, params: { project_id: @project.id }

    assert_select "input#evmsetting_threshold_sv[placeholder=?]", "-16.0"
    assert_select "input#evmsetting_caution_spi[placeholder=?]", "0.95"
    assert_select "input#evmsetting_caution_sv[placeholder=?]", "-8.0"
    assert_select "input#evmsetting_threshold_spi[placeholder=?]", "0.9"
  end

  # A short label at the left (a long one is folded in many lines), the whole of it below the field.
  def test_the_label_of_the_non_working_days_is_short
    get :new, params: { project_id: @project.id }

    assert_select "label[for=evmsetting_exclude_holidays]", text: I18n.t(:label_exclude_non_working_days)
    assert_select "input#evmsetting_exclude_holidays ~ em.info", text: I18n.t(:label_exclude_holidays)
  end

  def test_the_edit_page_shows_who_updated_it_in_a_box
    create_evm_setting

    get :edit, params: { project_id: @project.id, id: 1 }

    assert_select "div.box.tabular p", text: /#{User.find(2).name}/
  end
end

class EvmreportsInputPageTest < Redmine::ControllerTest
  tests EvmreportsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
    @baseline = create_baseline("baseline", Time.utc(2026, 1, 1),
                                [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])
  end

  def test_the_report_has_its_fields_in_a_box_and_no_id_twice
    get :new, params: { project_id: @project.id, baseline_id: @baseline.id, status_date: "2026-01-08",
                        bac: 60, pv: 32, ev: 20, ac: 16, sv: -12, cv: 4 }

    assert_response :success
    assert_select "div.box.tabular p > label[for=project_name]"
    # the date is shown in the format of the reader, and sent as it is
    assert_select "div.box.tabular input#status_date_shown[readonly][value=?]", "01/08/2026"
    assert_select "input[type=hidden]#project_evmreport_status_date[value=?]", "2026-01-08"
    ids = css_select("#content [id]").pluck("id")
    assert_empty ids.tally.select { |_id, count| count > 1 }.keys, "ids that are there twice"
    assert_select "table.evm-report-values input.evm-value", 13
  end

  # The date of the previous report is an input that is only shown (read only).
  def test_the_date_of_the_previous_report_is_shown_read_only
    get :new, params: { project_id: @project.id, baseline_id: @baseline.id, status_date: "2026-01-08",
                        bac: 60, pv: 32, ev: 20, ac: 16, sv: -12, cv: 4 }

    assert_select "input#previous_report_date[readonly]"
  end
end

# The pages new, edit and show of a baseline share the partial _form: the same fields, and the
# values of the baseline (BAC, the start and the due date) are always shown read only.
class EvmbaselinesInputPageTest < Redmine::ControllerTest
  tests EvmbaselinesController
  include EvmFunctionalTestSupport

  READ_ONLY_IDS = %w[bac start_date due_date].freeze

  def setup
    sign_in_as_project_member
    @baseline = create_baseline("baseline", Time.utc(2026, 1, 1),
                                [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])
  end

  def test_the_fields_of_the_baseline_are_the_same_on_the_three_pages
    [[:new, {}], [:edit, { id: @baseline.id }], [:show, { id: @baseline.id }]].each do |action, params|
      get action, params: { project_id: @project.id }.merge(params)

      assert_response :success
      assert_select "div.box.tabular input#evmbaseline_subject"
      assert_select "div.box.tabular input#evmbaseline_based_on"
      assert_select "div.box.tabular textarea#evmbaseline_description"
      READ_ONLY_IDS.each { |id| assert_select "input##{id}[readonly]" }
    end
  end

  def test_the_edit_page_shows_the_values_of_the_baseline
    get :edit, params: { project_id: @project.id, id: @baseline.id }

    assert_select "input#start_date[value=?]", "01/05/2026"
    assert_select "input#due_date[value=?]", "01/09/2026"
    assert_select "input#evmbaseline_subject[required]:not([readonly])"
  end

  def test_the_show_page_can_not_be_changed
    get :show, params: { project_id: @project.id, id: @baseline.id }

    assert_select "input#evmbaseline_subject[readonly]"
    assert_select "textarea#evmbaseline_description[readonly]"
    assert_select "input[type=submit]", 0
  end
end
