# evm setting model
class Evmsetting < ApplicationRecord
  # Indicators that are judged (late / caution / good).
  # SV and CV are thresholds in hours, the others are ratios.
  INDICATORS = %i[sv cv spi cpi cr].freeze
  HOUR_INDICATORS = %i[sv cv].freeze
  RATIO_INDICATORS = %i[spi cpi cr].freeze

  # "Late" is when the value is at or below the threshold, "caution" is when
  # it is below the caution threshold (and above the late one).
  # The late thresholds of the ratios are the columns threshold_spi, ... that
  # every setting has; the others are null until they are set.
  DEFAULT_LATE = { sv: -16.0, cv: -16.0 }.freeze
  DEFAULT_CAUTION = { sv: -8.0, cv: -8.0, spi: 0.95, cpi: 0.95, cr: 0.95 }.freeze

  COLOR_SCHEMES = %w[standard colorblind mono].freeze
  DEFAULT_COLOR_SCHEME = "standard".freeze
  DISPLAY_UNITS = %w[hour day].freeze
  DEFAULT_DISPLAY_UNIT = "hour".freeze

  # Relations
  belongs_to :project

  # Validate
  validates :etc_method,
            presence: true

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

  validates :threshold_sv, :threshold_cv, :caution_sv, :caution_cv,
            numericality: true,
            allow_nil: true

  validates :caution_spi, :caution_cpi, :caution_cr,
            numericality: { greater_than: 0, less_than_or_equal_to: 1.0 },
            allow_nil: true

  validates :color_scheme,
            inclusion: { in: COLOR_SCHEMES },
            allow_blank: true

  validates :display_unit,
            inclusion: { in: DISPLAY_UNITS },
            allow_blank: true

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
