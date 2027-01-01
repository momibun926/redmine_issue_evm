require File.expand_path("../test_helper", __dir__)

# config/routes.rb defines a route only for the actions that the controllers have.
class RoutesTest < ActiveSupport::TestCase
  INDEX_ONLY = %w[evms evmassignees evmversions evmtrackers evmparentissues evmexcludes
                  evmincompletes evmoverruns evmparenthours evmbaselinediffdetails].freeze

  def test_the_pages_that_only_show_have_the_index_route_alone
    INDEX_ONLY.each do |controller|
      assert_equal %w[index], routed_actions(controller), controller
    end
  end

  def test_the_baselines_and_the_reports_have_every_action
    %w[evmbaselines evmreports].each do |controller|
      assert_equal %w[create destroy edit index new preview show update], routed_actions(controller), controller
    end
  end

  def test_the_settings_are_made_and_edited
    assert_equal %w[create edit new update], routed_actions("evmsettings")
  end

  # The routes of the projects are those of Redmine: a second definition of
  # them here would show as a second route of the same request.
  def test_the_routes_of_the_projects_are_not_defined_again
    indexes = Rails.application.routes.routes.select do |route|
      route.defaults[:controller] == "projects" && route.defaults[:action] == "index" &&
        route.verb == "GET"
    end

    assert_equal 1, indexes.size
  end

  private

  def routed_actions(controller)
    routes = Rails.application.routes.routes.select { |route| route.defaults[:controller] == controller }
    routes.map { |route| route.defaults[:action] }.uniq.sort
  end
end
