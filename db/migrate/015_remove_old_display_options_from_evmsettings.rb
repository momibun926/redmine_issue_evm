# Remove evmsettings.view_performance and view_issuelist. The common setting
# page has no fields for them since 7.0.3, and nothing reads them.
#
# Rolling back adds the columns again, empty: the saved values are not restored.
class RemoveOldDisplayOptionsFromEvmsettings < ActiveRecord::Migration[8.1]
  COLUMNS = %i[view_performance view_issuelist].freeze

  def up
    COLUMNS.each do |name|
      remove_column :evmsettings, name if column_exists?(:evmsettings, name)
    end
  end

  def down
    COLUMNS.each do |name|
      add_column :evmsettings, name, :boolean unless column_exists?(:evmsettings, name)
    end
  end
end
