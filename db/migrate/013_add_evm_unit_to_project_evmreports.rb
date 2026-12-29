# The unit of the EVM values of a report: "hour" or "day" (Evmsetting::DISPLAY_UNITS).
#
# Until 7.0.6 the values were always saved in days, so the reports that are already there get
# "day" (the default of the column). A new report gets the unit of the setting.
class AddEvmUnitToProjectEvmreports < ActiveRecord::Migration[8.1]
  def change
    add_column :project_evmreports, :evm_unit, :string, null: false, default: "day"
  end
end
