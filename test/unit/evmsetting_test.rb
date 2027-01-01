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
    setting = build_setting(threshold_sv: -8, caution_sv: -4, caution_cpi: 0.95, color_scheme: "mono",
                            display_unit: "day")

    assert_equal(-8.0, setting.late_threshold(:sv))
    assert_equal(-4.0, setting.caution_threshold(:sv))
    assert_equal 0.95, setting.caution_threshold(:cpi)
    assert_equal "mono", setting.color_scheme_name
    assert_equal "day", setting.display_unit_name
  end

  def test_the_hours_of_sv_and_cv_may_be_zero_or_negative
    setting = build_setting(threshold_sv: -24, caution_sv: -1, threshold_cv: -2.5, caution_cv: 0)

    assert setting.valid?, setting.errors.full_messages.to_sentence
  end

  def test_the_hours_of_sv_and_cv_may_not_be_positive
    %i[threshold_sv threshold_cv caution_sv caution_cv].each do |name|
      setting = build_setting(name => 16)

      assert_not setting.valid?, name
      assert setting.errors.of_kind?(name, :less_than_or_equal_to), name
    end
  end

  def test_the_caution_of_the_hours_has_to_be_above_the_late_value
    assert_not build_setting(caution_sv: -20).valid?, "below the default late value of SV (-16 h)"
    assert_not build_setting(threshold_cv: -2, caution_cv: -2).valid?, "equal to the late value"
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

  # A number too large for a float ("1e999") becomes Infinity. MySQL cannot save a number as
  # large as "1e300" either.
  def test_the_hours_have_limits
    assert_predicate build_setting(basis_hours: 24, threshold_sv: -1_000_000, threshold_cv: -1_000_000), :valid?
    { basis_hours: [24.1, "1e300", "1e999"],
      threshold_sv: [-1_000_001, "-1e300", "-1e999"],
      threshold_cv: [-1_000_001, "-1e999"],
      caution_sv: [-1_000_001, "-1e999"],
      caution_cv: [-1_000_001, "-1e999"] }.each do |name, values|
      values.each do |value|
        setting = build_setting(name => value)

        assert_not setting.valid?, "#{name} #{value}"
        assert setting.errors.include?(name), "#{name} #{value}"
      end
    end
  end

  def test_the_color_scheme_and_the_unit_are_one_of_the_choices
    Evmsetting::COLOR_SCHEMES.each { |name| assert build_setting(color_scheme: name).valid?, name }
    Evmsetting::DISPLAY_UNITS.each { |name| assert build_setting(display_unit: name).valid?, name }
    assert build_setting(color_scheme: "", display_unit: "").valid?
    assert_not build_setting(color_scheme: "neon").valid?
    assert_not build_setting(display_unit: "week").valid?
  end

  def test_a_project_may_not_have_two_settings
    build_setting.save!
    setting = build_setting

    assert_not setting.valid?
    assert setting.errors.of_kind?(:project_id, :taken)
  end

  def test_another_project_may_have_its_own_setting
    build_setting.save!

    assert build_setting(project_id: 2).valid?
  end

  def test_the_database_refuses_a_second_setting_of_a_project
    build_setting.save!

    assert_raises(ActiveRecord::RecordNotUnique) { build_setting.save!(validate: false) }
  end

  # ---- region ------------------------------------------------------------

  def test_every_region_of_the_setting_page_is_accepted
    assert_empty(Holidays.available_regions.reject { |region| build_setting(region: region.to_s).valid? })
  end

  def test_a_region_that_the_holidays_gem_does_not_know_is_an_error
    ["xx", "", nil].each do |region|
      setting = build_setting(region: region)

      assert_not setting.valid?, region.inspect
      assert_equal [:region], setting.errors.attribute_names
    end
  end

  def test_the_etc_method_is_one_of_the_list
    setting = Evmsetting.new(etc_method: "banana")

    assert_not setting.valid?
    assert setting.errors.include?(:etc_method)
    Evmsetting::ETC_METHODS.each do |method|
      setting.etc_method = method
      setting.valid?

      assert_not setting.errors.include?(:etc_method), method
    end
  end

  private

  def build_setting(attributes = {})
    Evmsetting.new({ project_id: 1, user_id: 2, etc_method: "method2", basis_hours: 8,
                     threshold_spi: 0.9, threshold_cpi: 0.9, threshold_cr: 0.9,
                     region: "jp" }.merge(attributes))
  end
end
