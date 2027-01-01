require File.expand_path("../test_helper", __dir__)

# db/migrate/010_remove_view_version_from_evmsettings.rb removes the column
# that the common setting page has no field for.
class EvmsettingsColumnsTest < ActiveSupport::TestCase
  def test_the_setting_has_no_view_version_column
    assert_not ActiveRecord::Base.connection.column_exists?(:evmsettings, :view_version)
    assert_not Evmsetting.new.respond_to?(:view_version)
  end

  # db/migrate/011_add_judgement_columns_to_evmsettings.rb
  def test_the_setting_has_the_judgement_columns
    %i[threshold_sv threshold_cv caution_sv caution_cv caution_spi caution_cpi caution_cr].each do |name|
      assert_equal :float, Evmsetting.columns_hash[name.to_s]&.type, name.to_s
    end
    %i[color_scheme display_unit].each do |name|
      assert_equal :string, Evmsetting.columns_hash[name.to_s]&.type, name.to_s
    end
  end

  def test_the_judgement_columns_may_be_null
    Evmsetting.columns_hash.slice("threshold_sv", "caution_spi", "color_scheme", "display_unit").each_value do |column|
      assert column.null, column.name
    end
  end

  # db/migrate/015_remove_old_display_options_from_evmsettings.rb
  def test_the_setting_has_no_columns_of_the_old_display_options
    %w[view_performance view_issuelist].each do |name|
      assert_not Evmsetting.columns_hash.key?(name), name
    end
  end
end
