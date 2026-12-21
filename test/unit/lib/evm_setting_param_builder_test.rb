require File.expand_path("../../test_helper", __dir__)

# Unit tests for EvmSettingParamBuilder (lib/evm_setting_param_builder.rb), the
# module both BaseevmController#find_common_setting and
# EvmHookViewListener#view_projects_show_left use to turn an Evmsetting record
# into the cfg_param hash CalculateEvm and the views read.
#
# Two behaviors this test exists specifically to pin down:
#
# 1. The hash is keyed :etc_method, matching what CalculateEvm#initialize reads
#    (options[:etc_method]) -- not :calcetc, the key BaseevmController used to
#    write it under, which CalculateEvm never read back. Selecting method1 or
#    method3 in the EVM settings silently had no effect until this was fixed.
# 2. Every key CalculateEvm#initialize accepts is present, so a caller that
#    forgets one (as EvmHookViewListener used to forget all but basis_date and
#    baseline_id) can't happen again -- the hook's sidebar widget could
#    otherwise show different PV/SV than the main EVM page for any project
#    using exclude_holiday or region.
class EvmSettingParamBuilderTest < ActiveSupport::TestCase
  include EvmSettingParamBuilder

  CAUTION_KEYS = %i[caution_sv caution_cv caution_spi caution_cpi caution_cr].freeze

  def setup
    # A record that is not saved: the builder reads the defaults from the model (Evmsetting#late_threshold ...).
    @setting = Evmsetting.new(view_performance: true, view_issuelist: false, view_forecast: true,
                              threshold_spi: 0.9, threshold_cpi: 0.8, threshold_cr: 0.7,
                              etc_method: "method3", basis_hours: 8.0, exclude_holidays: true, region: "jp")
  end

  def test_maps_every_calculate_evm_option
    cfg_param = cfg_param_from_setting(@setting)

    assert_equal "method3", cfg_param[:etc_method]
    assert_equal true, cfg_param[:forecast]
    assert_equal 8.0, cfg_param[:working_hours]
    assert_equal true, cfg_param[:exclude_holiday]
    assert_equal "jp", cfg_param[:region]
  end

  def test_maps_the_display_only_options_the_views_read
    cfg_param = cfg_param_from_setting(@setting)

    assert_not cfg_param.key?(:display_performance), "the performance chart is always shown"
    assert_not cfg_param.key?(:display_incomplete), "the incomplete issues have a page of their own"
    assert_equal 0.9, cfg_param[:limit_spi]
    assert_equal 0.8, cfg_param[:limit_cpi]
    assert_equal 0.7, cfg_param[:limit_cr]
  end

  def test_a_setting_without_the_judgement_values_has_the_defaults
    cfg_param = cfg_param_from_setting(@setting)

    assert_equal [-16.0, -16.0], [cfg_param[:limit_sv], cfg_param[:limit_cv]]
    assert_equal [-8.0, -8.0, 0.95, 0.95, 0.95],
                 cfg_param.values_at(*CAUTION_KEYS)
    assert_equal "standard", cfg_param[:color_scheme]
    assert_equal "hour", cfg_param[:display_unit]
  end

  def test_maps_the_judgement_values_of_the_setting
    @setting.threshold_sv = -8.0
    @setting.threshold_cv = -4.0
    @setting.caution_sv = -2.0
    @setting.caution_cv = -1.0
    @setting.caution_spi = 0.95
    @setting.caution_cpi = 0.97
    @setting.caution_cr = 0.99
    @setting.color_scheme = "mono"
    @setting.display_unit = "day"
    cfg_param = cfg_param_from_setting(@setting)

    assert_equal [-8.0, -4.0], [cfg_param[:limit_sv], cfg_param[:limit_cv]]
    assert_equal [-2.0, -1.0, 0.95, 0.97, 0.99],
                 cfg_param.values_at(*CAUTION_KEYS)
    assert_equal "mono", cfg_param[:color_scheme]
    assert_equal "day", cfg_param[:display_unit]
  end

  def test_does_not_use_the_old_dead_calcetc_key
    cfg_param = cfg_param_from_setting(@setting)

    assert_not cfg_param.key?(:calcetc)
  end
end
