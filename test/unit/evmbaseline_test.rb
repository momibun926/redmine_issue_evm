require File.expand_path("../test_helper", __dir__)

# Evmbaseline: the subject is required, and the dates and BAC of a baseline are read from its issues.
class EvmbaselineTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :enabled_modules

  def setup
    @project = Project.find(1)
  end

  def test_the_subject_is_required
    baseline = Evmbaseline.new(project_id: @project.id, subject: "")

    assert_not baseline.valid?
    assert baseline.errors.key?(:subject)
  end

  def test_the_status_date_and_the_description_are_required
    baseline = Evmbaseline.new(project_id: @project.id, author_id: 2, subject: "plan")

    assert_not baseline.valid?
    assert_equal %i[based_on description], baseline.errors.attribute_names.sort
  end

  def test_a_baseline_with_a_subject_a_status_date_and_a_description_is_valid
    assert Evmbaseline.new(project_id: @project.id, author_id: 2, subject: "plan",
                           description: "d", based_on: Date.new(2026, 1, 1)).valid?
  end

  def test_the_subject_and_the_description_have_a_longest_length
    baseline = build_baseline(subject: "あ" * 255, description: "あ" * 16_000)

    assert_predicate baseline, :valid?
    baseline.assign_attributes(subject: "あ" * 256, description: "あ" * 16_001)
    assert_not baseline.valid?
    assert baseline.errors.of_kind?(:subject, :too_long)
    assert baseline.errors.of_kind?(:description, :too_long)
  end

  # PostgreSQL has no limit, so a longer text may already be saved
  def test_a_longer_text_saved_before_does_not_stop_the_change_of_another_field
    baseline = build_baseline
    baseline.save!
    baseline.update_columns(description: "a" * 16_001) # rubocop:disable Rails/SkipsModelValidations

    assert baseline.reload.update(subject: "new name")
    assert_not baseline.update(description: "a" * 16_002)
  end

  def test_the_dates_and_bac_come_from_the_issues_of_the_baseline
    baseline = create_baseline_with_issues([[Date.new(2026, 1, 12), Date.new(2026, 1, 16), 20.0],
                                            [Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.04]])

    assert_equal Date.new(2026, 1, 5), baseline.minimum_start_date
    assert_equal Date.new(2026, 1, 16), baseline.maximum_due_date
    assert_equal 60.0, baseline.bac
  end

  def test_the_summaries_are_the_dates_and_the_bac_of_each_baseline
    planned = create_baseline_with_issues([[Date.new(2026, 1, 12), Date.new(2026, 1, 16), 20.0],
                                           [Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.04]])
    empty = create_baseline_with_issues([])

    summaries = assert_queries_count(1) { Evmbaseline.summaries([planned, empty]) }

    assert_equal({ planned.id => [planned.minimum_start_date, planned.maximum_due_date, planned.bac] }, summaries)
  end

  def test_the_dates_and_the_bac_are_read_once_until_the_baseline_is_reloaded
    baseline = create_baseline_with_issues([[Date.new(2026, 1, 5), Date.new(2026, 1, 9), 8.0]])

    values = assert_queries_count(1) { [baseline.minimum_start_date, baseline.maximum_due_date, baseline.bac] }
    assert_equal [Date.new(2026, 1, 5), Date.new(2026, 1, 9), 8.0], values

    EvmbaselineIssue.where(evmbaseline_id: baseline.id).delete_all
    assert_equal 0.0, baseline.reload.bac
  end

  def test_an_issue_without_hours_does_not_move_the_period
    baseline = create_baseline_with_issues([[Date.new(2026, 1, 5), Date.new(2026, 1, 9), 8.0],
                                            [Date.new(2025, 12, 1), Date.new(2026, 3, 1), nil]])

    assert_equal [Date.new(2026, 1, 5), Date.new(2026, 1, 9)],
                 [baseline.minimum_start_date, baseline.maximum_due_date]
  end

  def test_the_period_is_of_all_the_issues_when_none_has_hours
    baseline = create_baseline_with_issues([[Date.new(2026, 1, 5), Date.new(2026, 1, 9), nil],
                                            [Date.new(2025, 12, 1), Date.new(2026, 3, 1), nil]])

    assert_equal [Date.new(2025, 12, 1), Date.new(2026, 3, 1)],
                 [baseline.minimum_start_date, baseline.maximum_due_date]
  end

  # an issue that starts after its due date is not in the plan, nor in the BAC
  def test_the_bac_is_of_the_issues_of_the_plan
    baseline = create_baseline_with_issues([[Date.new(2026, 1, 5), Date.new(2026, 1, 9), 10.0],
                                            [Date.new(2026, 2, 2), Date.new(2026, 1, 9), 5.0]])

    assert_equal 10.0, baseline.bac
    assert_equal 10.0, Evmbaseline.summaries([baseline])[baseline.id].last
  end

  def test_a_baseline_without_issues_has_no_dates_and_no_bac
    baseline = create_baseline_with_issues([])

    assert_nil baseline.minimum_start_date
    assert_nil baseline.maximum_due_date
    assert_equal 0.0, baseline.bac
  end

  def test_the_latest_baseline_is_the_newest_of_the_project
    old = Evmbaseline.create!(description: "d", based_on: Date.new(2026, 1, 1),
                              project_id: @project.id, author_id: 2, subject: "old", created_on: 2.days.ago)
    latest = Evmbaseline.create!(description: "d", based_on: Date.new(2026, 1, 1),
                                 project_id: @project.id, author_id: 2, subject: "latest", created_on: 1.day.ago)
    Evmbaseline.create!(description: "d", based_on: Date.new(2026, 1, 1),
                        project_id: 2, author_id: 2, subject: "other project", created_on: Time.current)

    assert_equal [latest, old], Evmbaseline.newest_first(@project).to_a
    assert_equal latest, Evmbaseline.latest_of(@project)
    assert_nil Evmbaseline.latest_of(Project.find(3))
  end

  def test_the_title_on_the_activity_page_tells_new_from_edited
    baseline = Evmbaseline.create!(description: "d", based_on: Date.new(2026, 1, 1),
                                   project_id: @project.id, author_id: 2, subject: "plan")

    assert_equal I18n.t(:label_activity_message_new), baseline.event_title

    baseline.update_columns(updated_on: baseline.created_on + 1.minute) # rubocop:disable Rails/SkipsModelValidations

    assert_equal I18n.t(:label_activity_message_edit), baseline.event_title
  end

  def test_the_activity_page_links_to_the_baseline
    baseline = Evmbaseline.create!(description: "d", based_on: Date.new(2026, 1, 1),
                                   project_id: @project.id, author_id: 2, subject: "plan")

    assert_equal({ controller: "evmbaselines", action: :show, project_id: @project, id: baseline.id },
                 baseline.event_url.except(:only_path))
  end

  def test_the_baselines_a_user_may_see_are_those_of_the_projects_with_the_permission
    EnabledModule.create!(project_id: @project.id, name: "Issuevm")
    baseline = Evmbaseline.create!(description: "d", based_on: Date.new(2026, 1, 1),
                                   project_id: @project.id, author_id: 2, subject: "plan")

    assert_includes Evmbaseline.visible(User.find(1)), baseline
    assert_not_includes Evmbaseline.visible(User.anonymous), baseline
  end

  def test_of_baselines_of_the_same_time_the_one_saved_last_is_the_latest
    project = Project.find(1)
    time = Time.utc(2026, 1, 1)
    first, second = %w[First Second].map do |subject|
      Evmbaseline.create!(project: project, author_id: 1, subject: subject, based_on: Date.new(2026, 1, 1),
                          description: "Plan", created_on: time)
    end

    assert_equal second, Evmbaseline.latest_of(project)
    assert_equal [second, first], Evmbaseline.newest_first(project).first(2)
  end

  private

  # @param [Array] rows [start date, due date, estimated hours] of each issue
  def build_baseline(attributes = {})
    Evmbaseline.new({ project_id: @project.id, author_id: 2, subject: "plan", description: "d",
                      based_on: Date.new(2026, 1, 1) }.merge(attributes))
  end

  def create_baseline_with_issues(rows)
    baseline = Evmbaseline.create!(description: "d", based_on: Date.new(2026, 1, 1),
                                   project_id: @project.id, author_id: 2, subject: "plan")
    rows.each_with_index do |(start_date, due_date, hours), i|
      EvmbaselineIssue.create!(evmbaseline_id: baseline.id, issue_id: i + 1, start_date: start_date,
                               due_date: due_date, estimated_hours: hours)
    end
    baseline
  end

  def test_the_basis_date_is_one_that_the_database_holds
    baseline = Evmbaseline.new(subject: "s", description: "d", project_id: 1, author_id: 1)

    %w[0999-12-31 10000-01-01].each do |date|
      baseline.based_on = date

      assert_not baseline.valid?, date
      assert_predicate baseline.errors[:based_on], :any?, date
    end

    baseline.based_on = "9999-12-31"

    assert_predicate baseline, :valid?
  end
end
