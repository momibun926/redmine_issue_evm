require File.expand_path("../test_helper", __dir__)

# Evmsetting: the judgement of SV, CV, SPI, CPI and CR (thresholds, color
# scheme) and the unit of the large values. The new columns may be null, and
# null is the default.
class EvmsettingTest < ActiveSupport::TestCase
  fixtures :projects

  def test_the_new_columns_may_be_null_and_the_setting_is_valid
    setting = build_setting

    assert setting.valid?, setting.errors.full_messages.to_sentence
  end

  def test_a_null_value_is_the_default
    setting = build_setting

    assert_equal(-16.0, setting.late_threshold(:sv))
    assert_equal(-16.0, setting.late_threshold(:cv))
    assert_equal 0.9, setting.late_threshold(:spi)
    cautions = Evmsetting::INDICATORS.map { |name| setting.caution_threshold(name) }
    assert_equal [-8.0, -8.0, 0.95, 0.95, 0.95], cautions
    assert_equal "standard", setting.color_scheme_name
    assert_equal "hour", setting.display_unit_name
  end

  def test_a_value_of_the_setting_is_used
    setting = build_setting(threshold_sv: -8, caution_sv: 4, caution_cpi: 0.95, color_scheme: "mono",
                            display_unit: "day")

    assert_equal(-8.0, setting.late_threshold(:sv))
    assert_equal 4.0, setting.caution_threshold(:sv)
    assert_equal 0.95, setting.caution_threshold(:cpi)
    assert_equal "mono", setting.color_scheme_name
    assert_equal "day", setting.display_unit_name
  end

  def test_the_hours_of_sv_and_cv_may_be_negative_or_positive
    setting = build_setting(threshold_sv: -24, caution_sv: -1, threshold_cv: -2.5, caution_cv: 3)

    assert setting.valid?, setting.errors.full_messages.to_sentence
  end

  def test_the_caution_of_the_hours_has_to_be_above_the_late_value
    assert_not build_setting(caution_sv: -20).valid?, "below the default late value of SV (-16 h)"
    assert_not build_setting(threshold_cv: 2, caution_cv: 2).valid?, "equal to the late value"
    assert_not build_setting(threshold_sv: -8).valid?, "at the default caution value of SV (-8 h)"
    assert build_setting(threshold_cv: -20, caution_cv: -18).valid?
  end

  def test_the_caution_of_the_ratios_is_above_the_late_value_and_up_to_one
    assert_not build_setting(threshold_spi: 0.9, caution_spi: 0.8).valid?
    assert_not build_setting(caution_cpi: 1.1).valid?
    assert_not build_setting(caution_cr: 0).valid?
    assert build_setting(threshold_cr: 0.8, caution_cr: 0.95).valid?
    assert build_setting(caution_spi: 1.0).valid?
  end

  def test_the_late_value_of_the_ratios_is_still_required_and_below_one
    assert_not build_setting(threshold_spi: nil).valid?
    assert_not build_setting(threshold_cpi: 1.0).valid?
  end

  def test_the_values_have_to_be_numbers
    assert_not build_setting(threshold_sv: "abc").valid?
    assert_not build_setting(caution_cv: "abc").valid?
  end

  def test_the_color_scheme_and_the_unit_are_one_of_the_choices
    Evmsetting::COLOR_SCHEMES.each { |name| assert build_setting(color_scheme: name).valid?, name }
    Evmsetting::DISPLAY_UNITS.each { |name| assert build_setting(display_unit: name).valid?, name }
    assert build_setting(color_scheme: "", display_unit: "").valid?
    assert_not build_setting(color_scheme: "neon").valid?
    assert_not build_setting(display_unit: "week").valid?
  end

  private

  def build_setting(attributes = {})
    Evmsetting.new({ project_id: 1, user_id: 2, etc_method: "method2", basis_hours: 8,
                     threshold_spi: 0.9, threshold_cpi: 0.9, threshold_cr: 0.9,
                     region: "jp" }.merge(attributes))
  end
end
