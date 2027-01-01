require File.expand_path("evm_calculation_test_helper", __dir__)

# Unit tests for EvmHookViewListener#view_projects_show_left
# (lib/evm_hook_view_listener.rb), the hook that renders the EVM widget on the
# project overview page.
#
# The database-backed collaborators are stubbed:
# - Evmsetting.find_by         -> an Evmsetting that is not saved (the project's EVM setting)
# - BaselineDataFetcher.selectable_baseline_list -> an Array of plain Structs
# - #build_project_evm         -> records what it was called with
# - the controller             -> records the partial and locals it was asked to render
# so what is tested is the hook's own logic: which cases render an EVM at
# all, how the cfg_param is assembled, and what is handed to the partial.
# (ProjectEvmBuilder and EvmSettingParamBuilder have their own tests.)
class EvmHookViewListenerTest < ActiveSupport::TestCase
  HookFakeProject = Struct.new(:id)
  HookFakeBaseline = Struct.new(:id, :subject)

  # Records the render call the hook makes via context[:controller].send(...)
  class HookFakeController
    attr_reader :rendered

    def render_to_string(options)
      @rendered = options
      "rendered"
    end
  end

  def setup
    @listener = EvmHookViewListener.instance
    @controller = HookFakeController.new
    @project = HookFakeProject.new(7)
    @context = { project: @project, controller: @controller }
    # A record that is not saved (the builder reads the defaults from the model)
    @setting = Evmsetting.new(view_forecast: true,
                              threshold_spi: 0.9, threshold_cpi: 0.8, threshold_cr: 0.7,
                              etc_method: "method3", basis_hours: 8.0, exclude_holidays: true, region: "jp")
    @build_calls = []
    @build_stub = lambda do |project, cfg_param|
      @build_calls << [project, cfg_param.dup]
      :project_evm
    end
  end

  def test_without_the_permission_it_renders_nothing_and_builds_no_evm
    result = stub_method(User.current, :allowed_to?, false) do
      @listener.view_projects_show_left(@context)
    end

    assert_equal "", result
    assert_nil @controller.rendered
  end

  def test_without_an_evm_setting_it_renders_the_partial_with_nothing_and_builds_no_evm
    result = allowed do
      stub_method(Evmsetting, :find_by, nil) do
        stub_method(@listener, :build_project_evm, @build_stub) do
          @listener.view_projects_show_left(@context)
        end
      end
    end

    assert_equal "rendered", result
    assert_empty @build_calls
    assert_equal "hooks/view_projects_show_left", @controller.rendered[:partial]
    assert_equal({ project: @context[:project], evm: nil, cfg_param: nil, working_hours: nil, baseline_subject: nil },
                 @controller.rendered[:locals])
  end

  def test_looks_the_setting_up_by_the_projects_id
    received = nil
    finder = lambda do |conditions|
      received = conditions
      nil
    end

    allowed do
      stub_method(Evmsetting, :find_by, finder) do
        @listener.view_projects_show_left(@context)
      end
    end

    assert_equal({ project_id: 7 }, received)
  end

  def test_with_a_setting_and_no_baseline_it_builds_the_evm_from_the_setting
    render_with(@setting, [])

    assert_equal 1, @build_calls.length
    project, cfg_param = @build_calls.first
    assert_same @project, project
    # the settings-derived keys (EvmSettingParamBuilder) ...
    assert_equal "method3", cfg_param[:etc_method]
    assert_equal true, cfg_param[:exclude_holiday]
    assert_equal "jp", cfg_param[:region]
    assert_equal 8.0, cfg_param[:working_hours]
    # ... plus the basis date, and no baseline_id since there is no baseline
    assert_kind_of Date, cfg_param[:basis_date]
    assert_not cfg_param.key?(:baseline_id)
    assert_equal({ project: @context[:project], evm: :project_evm, cfg_param: cfg_param, working_hours: 8.0,
                   baseline_subject: nil },
                 @controller.rendered[:locals])
  end

  def test_with_baselines_it_uses_the_first_one_and_shows_its_subject
    latest = HookFakeBaseline.new(31, "latest baseline")
    older = HookFakeBaseline.new(12, "older baseline")

    render_with(@setting, [latest, older])

    _project, cfg_param = @build_calls.first
    assert_equal 31, cfg_param[:baseline_id]
    assert_equal "latest baseline", @controller.rendered[:locals][:baseline_subject]
  end

  private

  # Runs the block as a user who can view the EVM of the project
  def allowed(&)
    stub_method(User.current, :allowed_to?, true, &)
  end

  # Runs the hook with the setting / baseline list stubbed in
  def render_with(setting, baselines)
    allowed do
      stub_method(Evmsetting, :find_by, setting) do
        stub_method(BaselineDataFetcher, :selectable_baseline_list, baselines) do
          stub_method(@listener, :build_project_evm, @build_stub) do
            @listener.view_projects_show_left(@context)
          end
        end
      end
    end
  end
end
