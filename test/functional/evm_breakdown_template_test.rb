require File.expand_path("evm_functional_test_helper", __dir__)

# EvmBreakdownController: a page of the breakdown must say what it breaks down by.
class EvmBreakdownTemplateTest < ActiveSupport::TestCase
  def test_a_subclass_must_have_the_methods_of_the_template
    controller = Class.new(EvmBreakdownController).new

    [[:breakdown_param], [:selectable_options], [:offered_ids], [:evm_inputs_for, "1"]].each do |method, *args|
      error = assert_raises(NotImplementedError) { controller.send(method, *args) }
      assert_includes error.message, "##{method}"
    end
  end
end
