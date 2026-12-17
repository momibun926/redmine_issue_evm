require File.expand_path("../../test_helper", __dir__)

# EvmCardHelper: the judgement of SV, CV, SPI, CPI and CR, the badges and the
# cards of the main page.
class EvmCardHelperTest < ActionView::TestCase
  include Redmine::I18n
  include EvmCardHelper

  # The defaults of the common setting (see Evmsetting).
  CFG_PARAM = { limit_sv: -16.0, limit_cv: -16.0, limit_spi: 0.9, limit_cpi: 0.9, limit_cr: 0.9,
                caution_sv: 0.0, caution_cv: 0.0, caution_spi: 1.0, caution_cpi: 1.0, caution_cr: 1.0 }.freeze

  def setup
    set_language_if_valid "en"
  end

  # ---- evm_judgement --------------------------------------------------------

  def test_the_ratios_are_late_at_or_below_the_limit
    %i[spi cpi cr].each do |indicator|
      assert_equal :late, evm_judgement(indicator, 0.9, CFG_PARAM), indicator
      assert_equal :late, evm_judgement(indicator, 0.0, CFG_PARAM), indicator
    end
  end

  def test_the_ratios_need_caution_above_the_limit_and_below_the_caution_value
    assert_equal :caution, evm_judgement(:spi, 0.91, CFG_PARAM)
    assert_equal :caution, evm_judgement(:cr, 0.99, CFG_PARAM)
  end

  def test_the_ratios_are_good_at_or_above_the_caution_value
    assert_equal :good, evm_judgement(:cpi, 1.0, CFG_PARAM)
    assert_equal :good, evm_judgement(:cpi, 1.3, CFG_PARAM)
  end

  def test_the_hours_are_judged_with_their_own_thresholds
    assert_equal :late, evm_judgement(:sv, -16.0, CFG_PARAM)
    assert_equal :late, evm_judgement(:cv, -55.0, CFG_PARAM)
    assert_equal :caution, evm_judgement(:sv, -11.0, CFG_PARAM)
    assert_equal :caution, evm_judgement(:cv, -0.5, CFG_PARAM)
    assert_equal :good, evm_judgement(:sv, 0.0, CFG_PARAM)
    assert_equal :good, evm_judgement(:cv, 12.0, CFG_PARAM)
  end

  def test_the_thresholds_of_the_setting_are_used
    cfg_param = CFG_PARAM.merge(limit_sv: -40.0, caution_sv: -8.0)

    assert_equal :good, evm_judgement(:sv, -8.0, cfg_param)
    assert_equal :caution, evm_judgement(:sv, -16.0, cfg_param)
    assert_equal :late, evm_judgement(:sv, -40.0, cfg_param)
  end

  def test_a_value_that_is_not_a_number_has_no_judgement
    assert_nil evm_judgement(:spi, "-", CFG_PARAM)
    assert_nil evm_judgement(:sv, nil, CFG_PARAM)
  end

  # ---- badges -------------------------------------------------------------

  def test_a_badge_has_the_class_the_symbol_and_the_text_of_the_state
    EvmCardHelper::JUDGEMENT_STATES.each do |state|
      html = Nokogiri::HTML.fragment(evm_judgement_badge(:spi, state))
      badge = html.at("span.evm-badge.evm-badge-#{state}")
      assert badge, state
      assert_equal l(:"label_state_schedule_#{state}"), badge.text
      assert_equal "true", badge.at("svg")["aria-hidden"]
      assert_operator badge.css("svg path").size, :>=, 1
    end
  end

  def test_the_states_have_different_symbols
    paths = EvmCardHelper::JUDGEMENT_STATES.map { |state| EvmCardHelper::BADGE_SYMBOLS.fetch(state) }

    assert_equal paths.uniq.size, paths.size
  end

  def test_no_badge_without_a_state
    assert_nil evm_judgement_badge(:sv, nil)
  end

  # The words of the judgement by what the indicator is about.
  def test_the_text_of_a_judgement_is_in_the_words_of_the_indicator
    I18n.with_locale(:ja) do
      assert_equal %w[予定どおり やや遅れ 遅れ], judgement_texts(:sv)
      assert_equal "遅れ", evm_judgement_text(:spi, :late)
      assert_equal %w[予算内 やや超過 超過], judgement_texts(:cv)
      assert_equal "超過", evm_judgement_text(:cpi, :late)
      assert_equal %w[健全 注意 要対策], judgement_texts(:cr)
    end
  end

  def test_the_variance_badges
    changed = Nokogiri::HTML.fragment(evm_variance_badge(true))
    unchanged = Nokogiri::HTML.fragment(evm_variance_badge(false))

    assert_equal l(:label_variance_changed), changed.at("span.evm-badge-changed").text
    assert changed.at("svg")
    assert_equal l(:label_variance_unchanged), unchanged.at("span.evm-badge-unchanged").text
    assert_nil unchanged.at("svg")
  end

  # ---- cards --------------------------------------------------------------

  def test_a_card_of_a_value
    html = Nokogiri::HTML.fragment(evm_card("PV", "260", caption: "Planned", unit: "h", sub: "32.5 days", kind: :pv))
    card = html.at("div.evm-card.evm-card-pv")

    assert card
    assert_equal "PV", card.at(".evm-card-head .evm-card-name").text
    assert_includes card.at(".evm-card-head").text, "Planned"
    assert_equal "260 h", card.at(".evm-card-value").text
    assert_equal " h", card.at(".evm-card-value .evm-card-unit").text
    assert_equal "32.5 days", card.at(".evm-card-sub").text
  end

  def test_a_card_with_a_judgement
    state = evm_judgement(:spi, 0.79, CFG_PARAM)
    html = Nokogiri::HTML.fragment(evm_card("SPI", "0.79", badge: evm_judgement_badge(:spi, state), kind: state))

    assert html.at("div.evm-card.evm-card-late .evm-card-head span.evm-badge-late")
    assert_nil html.at(".evm-card-sub")
    assert_nil html.at(".evm-card-unit")
  end

  def test_the_text_of_a_card_is_escaped
    html = evm_card("<b>", "<i>1</i>", sub: "<script>")

    assert_not_includes html, "<b>"
    assert_not_includes html, "<script>"
  end

  # ---- page class, numbers --------------------------------------------------

  def test_the_page_class_has_the_color_scheme
    assert_equal "evm-page evm-scheme-mono", evm_page_class(color_scheme: "mono")
    assert_equal "evm-page evm-scheme-standard", evm_page_class({})
    assert_equal "evm-page evm-scheme-standard", evm_page_class(nil)
  end

  def test_hours_in_the_unit_of_the_setting_and_the_other_unit_below
    assert_equal ["420", "h", "52.5 #{l(:label_day_plural)}"], evm_hours_and_days(420.0, 8.0, "hour")
    assert_equal ["52.5", l(:label_day_plural), "420 h"], evm_hours_and_days(420.0, 8.0, "day")
    assert_equal ["-55", "h", "-6.9 #{l(:label_day_plural)}"], evm_hours_and_days(-55, 8, "hour")
  end

  def test_hours_without_the_basis_hours_have_no_days
    assert_equal ["12.5", "h", nil], evm_hours_and_days(12.5, nil, "day")
  end

  def test_ratios_have_two_decimals
    assert_equal "0.95", evm_ratio(0.95)
    assert_equal "0.75", evm_ratio(0.749)
    assert_equal "1.00", evm_ratio(1)
    assert_equal "-", evm_ratio(nil)
  end

  def test_numbers_are_rounded_to_one_decimal
    assert_equal "420", evm_number(420.0)
    assert_equal "0.8", evm_number(0.79)
    assert_equal "-6.9", evm_number(-6.875)
    assert_equal "0", evm_number(nil)
  end

  private

  def judgement_texts(indicator)
    EvmCardHelper::JUDGEMENT_STATES.map { |state| evm_judgement_text(indicator, state) }
  end
end
