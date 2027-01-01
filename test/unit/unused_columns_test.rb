require File.expand_path("../test_helper", __dir__)
require File.expand_path("../../db/migrate/014_remove_unused_columns", __dir__)

# db/migrate/014_remove_unused_columns.rb removes the columns that nothing reads.
class UnusedColumnsTest < ActiveSupport::TestCase
  # the test adds and removes columns, which a transaction cannot undo on MySQL
  self.use_transactional_tests = false

  teardown do
    migrate(:up)
    ProjectEvmreport.where(report_text: "unused columns").delete_all
  end

  def test_the_unused_columns_are_gone
    assert_not Evmbaseline.columns_hash.key?("state")
    assert_not Evmbaseline.columns_hash.key?("update_id")
    assert_not ProjectEvmreport.columns_hash.key?("create_user_id")
  end

  def test_a_report_without_an_author_gets_the_user_who_created_it
    migrate(:down)
    old = create_report(author_id: nil, create_user_id: 2)
    current = create_report(author_id: 3, create_user_id: 3)

    migrate(:up)

    assert_equal([2, 3], [old, current].map { |report| report.reload.author_id })
  end

  def test_rolling_back_fills_the_creator_from_the_author
    report = create_report(author_id: 2)

    migrate(:down)

    assert_equal 2, ProjectEvmreport.find(report.id).create_user_id
  end

  private

  def create_report(attributes)
    ProjectEvmreport.create!({ project_id: 1, status_date: Date.new(2026, 1, 8),
                               report_text: "unused columns" }.merge(attributes))
  end

  def migrate(direction)
    ActiveRecord::Migration.suppress_messages { RemoveUnusedColumns.new.migrate(direction) }
    [Evmbaseline, ProjectEvmreport].each(&:reset_column_information)
  end
end
