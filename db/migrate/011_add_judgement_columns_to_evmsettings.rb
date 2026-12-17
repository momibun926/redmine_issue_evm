# Judgement of SV, CV, SPI, CPI and CR (thresholds and color scheme) and the
# unit of the large values. Every new column may be null: null means the
# default value (see Evmsetting).
#
# threshold_spi, threshold_cpi and threshold_cr already hold the "late"
# threshold of the ratios, so they are not added again.
#
# view_performance and view_issuelist stay as they are: the screens will not
# read them, but the columns are not removed here.
#
class AddJudgementColumnsToEvmsettings < ActiveRecord::Migration[8.1]
  FLOAT_COLUMNS = %i[threshold_sv threshold_cv
                     caution_sv caution_cv caution_spi caution_cpi caution_cr].freeze
  STRING_COLUMNS = %i[color_scheme display_unit].freeze

  def up
    FLOAT_COLUMNS.each do |name|
      add_column :evmsettings, name, :float unless column_exists?(:evmsettings, name)
    end
    STRING_COLUMNS.each do |name|
      add_column :evmsettings, name, :string unless column_exists?(:evmsettings, name)
    end
  end

  def down
    (FLOAT_COLUMNS + STRING_COLUMNS).each do |name|
      remove_column :evmsettings, name if column_exists?(:evmsettings, name)
    end
  end
end
