require File.expand_path("../test_helper", __dir__)
%w[evm_benchmark seeder runner stage_runner].each do |name|
  require File.expand_path("../../tools/benchmark/#{name}", __dir__)
end

# The benchmark (tools/benchmark) calls the calculations of the pages on its own: it is run once with
# a few issues, so that a change of their arguments that it does not follow is found.
class BenchmarkTest < ActiveSupport::TestCase
  fixtures :users, :email_addresses, :roles, :issue_statuses, :trackers, :workflows, :enumerations

  ISSUES = 20

  def test_the_data_is_made_measured_and_deleted
    project = EvmBenchmark::Seeder.new(ISSUES).run

    assert_equal ISSUES, Issue.where(project_id: project.id).count
    assert_measures_every_page
    assert_measures_every_step

    EvmBenchmark.cleanup!

    assert_nil EvmBenchmark.project
    assert_not User.exists?(["login LIKE ?", "#{EvmBenchmark::Seeder::ASSIGNEE_LOGIN}-%"])
  end

  def test_no_mail_is_composed_while_the_data_is_made
    Setting.notified_events = %w[issue_added issue_updated]
    adapter = Mailer::DeliveryJob.queue_adapter
    composed = 0
    count = ->(*) { composed += 1 }

    ActiveSupport::Notifications.subscribed(count, "process.action_mailer") do
      EvmBenchmark::Seeder.new(ISSUES).run
    end

    assert_equal 0, composed
    assert_same adapter, Mailer::DeliveryJob.queue_adapter
  end

  private

  def assert_measures_every_page
    out = StringIO.new
    results = EvmBenchmark::Runner.new(repeat: 1, out: out).run

    # 8 pages, with and without the holidays and the baseline
    assert_equal 32, results.size
    assert(results.all? { |result| result[:queries].positive? })
    assert_includes out.string, "#{ISSUES} issues"
  end

  def assert_measures_every_step
    out = StringIO.new
    stages = EvmBenchmark::StageRunner.new(repeat: 1, out: out).run

    names = stages.pluck(:name)
    # the baseline of the data: its issues are read, and the EV and the AC are of them
    assert_includes names, "read planned issues"
    assert_includes names, "read their costs"
    assert_includes out.string, "total"
  end
end
