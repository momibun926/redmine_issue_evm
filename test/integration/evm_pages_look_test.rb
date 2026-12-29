require File.expand_path("../functional/evm_functional_test_helper", __dir__)

# What every page of the plugin has in common: the color scheme of the setting.
class EvmPagesLookTest < Redmine::IntegrationTest
  include EvmFunctionalTestSupport

  PAGES = %w[evms evmversions evmassignees evmparentissues evmtrackers evmincompletes evmoverruns
             evmexcludes evmparenthours evmbaselinediffdetails evmbaselines evmbaselines/new
             evmreports evmreports/new].freeze

  def setup
    @project = create_evm_scenario_project
    Role.find(1).add_permission!(*EvmFunctionalTestSupport::PLUGIN_PERMISSIONS)
    create_evm_setting(color_scheme: "mono")
    @baseline = create_baseline("plan", Time.utc(2026, 1, 1),
                                [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])
    log_user("jsmith", "jsmith")
  end

  def test_every_page_has_the_color_scheme_of_the_setting
    of_a_record = ["evmsettings/#{@project.id}/edit", "evmbaselines/#{@baseline.id}", "evmbaselines/#{@baseline.id}/edit"]
    (PAGES + of_a_record).each do |page|
      get "/projects/#{@project.id}/#{page}",
          params: { basis_date: "2026-01-08", status_date: "2026-01-08", baseline_id: @baseline.id }

      assert_response :success, page
      assert_select "#content > div.evm-page.evm-scheme-mono", 1, page
    end
  end
end
