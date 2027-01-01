# evm setting model: the EVM setting of a project (one for each project).
class Evmsetting < ApplicationRecord
  # Indicators that are judged (late / caution / good).
  # SV and CV are thresholds in hours, the others are ratios.
  INDICATORS = %i[sv cv spi cpi cr].freeze
  # Indicators judged on hours
  HOUR_INDICATORS = %i[sv cv].freeze
  # Indicators judged on ratios
  RATIO_INDICATORS = %i[spi cpi cr].freeze

  # "Late" is when the value is at or below the threshold, "caution" is when
  # it is below the caution threshold (and above the late one).
  # The late thresholds of the ratios are the columns threshold_spi, ... that
  # every setting has; the others are null until they are set.
  DEFAULT_LATE = { sv: -16.0, cv: -16.0 }.freeze
  # The caution thresholds when the setting has none
  DEFAULT_CAUTION = { sv: -8.0, cv: -8.0, spi: 0.95, cpi: 0.95, cr: 0.95 }.freeze

  # Color schemes of the judgement
  COLOR_SCHEMES = %w[standard colorblind mono].freeze
  # The color scheme when the setting has none
  DEFAULT_COLOR_SCHEME = "standard".freeze
  # The methods of ETC (see CalculateEvmLogic::CompletionForecast#etc_div_value)
  ETC_METHODS = %w[method1 method2 method3].freeze
  # Units the values are shown in
  DISPLAY_UNITS = %w[hour day].freeze
  # The unit when the setting has none
  DEFAULT_DISPLAY_UNIT = "hour".freeze

  # Relations
  belongs_to :project

  # Validate
  # A project has at most one setting (the index on project_id is unique too,
  # see 012_add_unique_index_to_evmsettings.rb).
  validates :project_id, uniqueness: true, allow_nil: true

  validates :etc_method,
            presence: true,
            inclusion: { in: ETC_METHODS, allow_blank: true }

  validates :basis_hours,
            presence: true,
            numericality: { greater_than: 0 }

  validates :threshold_spi,
            presence: true,
            numericality: { greater_than: 0, less_than_or_equal_to: 0.99 }

  validates :threshold_cpi,
            presence: true,
            numericality: { greater_than: 0, less_than_or_equal_to: 0.99 }

  validates :threshold_cr,
            presence: true,
            numericality: { greater_than: 0, less_than_or_equal_to: 0.99 }

  # SV and CV are judged on hours behind the plan or over the budget, which
  # are negative. A positive threshold would judge a project ahead of the
  # plan as late, so only zero and negative values are allowed.
  validates :threshold_sv, :threshold_cv, :caution_sv, :caution_cv,
            numericality: { less_than_or_equal_to: 0 },
            allow_nil: true

  validates :caution_spi, :caution_cpi, :caution_cr,
            numericality: { greater_than: 0, less_than_or_equal_to: 1.0 },
            allow_nil: true

  # The holidays gem raises an error for a region it does not know
  validates :region,
            inclusion: { in: ->(_setting) { Holidays.available_regions.map(&:to_s) } }

  validates :color_scheme,
            inclusion: { in: COLOR_SCHEMES },
            allow_blank: true

  validates :display_unit,
            inclusion: { in: DISPLAY_UNITS },
            allow_blank: true

  validate :hours_are_finite
  validate :caution_is_above_late

  # @param [Symbol] indicator one of INDICATORS
  # @return [Float] the value at or below which the indicator is late
  def late_threshold(indicator)
    self[:"threshold_#{indicator}"] || DEFAULT_LATE.fetch(indicator)
  end

  # @param [Symbol] indicator one of INDICATORS
  # @return [Float] the value below which the indicator needs caution
  def caution_threshold(indicator)
    self[:"caution_#{indicator}"] || DEFAULT_CAUTION.fetch(indicator)
  end

  # @return [String] one of COLOR_SCHEMES
  def color_scheme_name
    color_scheme.presence || DEFAULT_COLOR_SCHEME
  end

  # @return [String] one of DISPLAY_UNITS
  def display_unit_name
    display_unit.presence || DEFAULT_DISPLAY_UNIT
  end

  private

  # A number too large for a float ("1e999") becomes Infinity, which the checks of one side let
  # through. The other numbers have a limit on both sides.
  def hours_are_finite
    %i[basis_hours threshold_sv threshold_cv caution_sv caution_cv].each do |name|
      errors.add(name, :not_a_number) if self[name]&.infinite?
    end
  end

  # The caution threshold has to be above the late one, or no value would be
  # judged "caution".
  def caution_is_above_late
    INDICATORS.each do |indicator|
      late = self[:"threshold_#{indicator}"] || DEFAULT_LATE[indicator]
      caution = self[:"caution_#{indicator}"] || DEFAULT_CAUTION[indicator]
      next if late.nil? || caution.nil? || caution > late

      errors.add(:"caution_#{indicator}", :greater_than, count: late)
    end
  end
end
