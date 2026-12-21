require File.expand_path("../test_helper", __dir__)

# Every controller of the plugin that has pages has its helper, and the
# helper includes CommonHelper: the shared partials (the top right, the
# issue list, ...) use its methods. A page without it fails with
# "undefined method" only when it is rendered.
class HelpersTest < ActiveSupport::TestCase
  # Base classes, without pages of their own
  BASE_CONTROLLERS = %w[baseevm evm_breakdown evm_risk_issues].freeze

  def test_every_controller_with_pages_has_a_helper_with_common_helper
    controllers = Dir[File.expand_path("../../app/controllers/*_controller.rb", __dir__)].map do |path|
      File.basename(path, "_controller.rb")
    end
    (controllers - BASE_CONTROLLERS).each do |name|
      helper = "#{name.camelize}Helper".safe_constantize
      assert helper, "app/helpers/#{name}_helper.rb is missing"
      assert_includes helper.ancestors, CommonHelper, "#{helper} does not include CommonHelper"
    end
  end
end
