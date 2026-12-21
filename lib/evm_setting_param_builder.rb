# Builds the shared cfg_param hash (EVM calculation + display options) from
# an Evmsetting record.
#
# Used by BaseevmController#find_common_setting (the EVM pages) and
# EvmHookViewListener#view_projects_show_left (the project overview), so that
# both pass the same options -- holidays, region, ETC method and so on -- to
# the calculation. The ETC method goes under :etc_method, the key
# CalculateEvmLogic::CalculateEvm reads.
module EvmSettingParamBuilder
  # @param [Evmsetting] evm_setting the project's EVM plugin settings record
  # @return [Hash] cfg_param: the display options BaseevmController's views
  #   read (:limit_spi,
  #   :limit_cpi, :limit_cr, the judgement of SV and CV and the cautions,
  #   :color_scheme, :display_unit) plus every option CalculateEvmLogic::CalculateEvm#initialize
  #   accepts (:forecast, :etc_method, :working_hours, :exclude_holiday,
  #   :region). Callers still need to add their own request-specific keys
  #   (:basis_date, :baseline_id, ...) on top of this.
  def cfg_param_from_setting(evm_setting)
    chart_param_from_setting(evm_setting).merge(calculation_param_from_setting(evm_setting))
  end

  # @param [Evmsetting] evm_setting the project's EVM plugin settings record
  # @return [Hash] chart and EVM value table options
  def chart_param_from_setting(evm_setting)
    {
      # plugin setting: chart and EVM value table
      forecast: evm_setting.view_forecast,
      limit_spi: evm_setting.threshold_spi,
      limit_cpi: evm_setting.threshold_cpi,
      limit_cr: evm_setting.threshold_cr
    }.merge(judgement_param_from_setting(evm_setting))
  end

  # The judgement of the indicators: each indicator is "late" at or below
  # limit_<indicator> and needs "caution" below caution_<indicator>. A value
  # the setting does not have (null) is the default of Evmsetting.
  #
  # @param [Evmsetting] evm_setting the project's EVM plugin settings record
  # @return [Hash] limit_sv, limit_cv, caution_sv, ... caution_cr, color_scheme, display_unit
  def judgement_param_from_setting(evm_setting)
    display = { color_scheme: evm_setting.color_scheme_name, display_unit: evm_setting.display_unit_name }
    display.merge(judgement_late_param(evm_setting), judgement_caution_param(evm_setting))
  end

  # @param [Evmsetting] evm_setting the project's EVM plugin settings record
  # @return [Hash] limit_sv, limit_cv (the late thresholds in hours)
  def judgement_late_param(evm_setting)
    Evmsetting::HOUR_INDICATORS.to_h { |indicator| [:"limit_#{indicator}", evm_setting.late_threshold(indicator)] }
  end

  # @param [Evmsetting] evm_setting the project's EVM plugin settings record
  # @return [Hash] caution_sv, caution_cv, caution_spi, caution_cpi, caution_cr
  def judgement_caution_param(evm_setting)
    Evmsetting::INDICATORS.to_h { |indicator| [:"caution_#{indicator}", evm_setting.caution_threshold(indicator)] }
  end

  # @param [Evmsetting] evm_setting the project's EVM plugin settings record
  # @return [Hash] options of EVM calculation
  def calculation_param_from_setting(evm_setting)
    {
      # plugin setting: calculation evm
      etc_method: evm_setting.etc_method,
      working_hours: evm_setting.basis_hours,
      # plugin setting: holiday region
      exclude_holiday: evm_setting.exclude_holidays,
      region: evm_setting.region
    }
  end
end
