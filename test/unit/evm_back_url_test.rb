require File.expand_path("../test_helper", __dir__)

# EvmBackUrl: the page a page was opened from (back_url), accepted only as a
# path of this Redmine, and the name that the "Back" link takes from it.
class EvmBackUrlTest < ActiveSupport::TestCase
  def test_a_path_of_this_redmine_is_accepted_with_its_query
    assert_equal "/projects/a/evms?basis_date=2026-01-08&evmbaseline_id=5",
                 EvmBackUrl.safe_path("/projects/a/evms?basis_date=2026-01-08&evmbaseline_id=5")
  end

  def test_what_is_not_a_path_of_this_redmine_is_refused
    ["https://example.com/", "//example.com/", "/\\example.com", "evms", "", "javascript:alert(1)",
     "/a\nb", "/a\u0000b", "/#{'a' * EvmBackUrl::MAX_LENGTH}", nil, %w[/a], { a: "/a" }].each do |value|
      assert_nil EvmBackUrl.safe_path(value), value.inspect
    end
  end

  def test_under_a_relative_url_root_only_the_paths_under_it_are_accepted
    assert_equal "/redmine/projects/a/evms", EvmBackUrl.safe_path("/redmine/projects/a/evms", "/redmine")
    assert_equal "/redmine?a=1", EvmBackUrl.safe_path("/redmine?a=1", "/redmine")
    assert_nil EvmBackUrl.safe_path("/projects/a/evms", "/redmine")
    assert_nil EvmBackUrl.safe_path("/redmine2/projects/a/evms", "/redmine")
  end

  def test_the_pages_of_the_plugin_have_names
    {
      "/projects/a/evms" => :label_nav_main,
      "/projects/a/evmversions?basis_date=2026-01-08" => :label_nav_version,
      "/projects/a/evmassignees" => :label_nav_assignee,
      "/projects/a/evmparentissues" => :label_nav_parent_issue,
      "/projects/a/evmtrackers" => :label_nav_tracker,
      "/projects/a/evmincompletes" => :label_nav_incomplete,
      "/projects/a/evmoverruns" => :label_nav_overrun,
      "/projects/a/evmexcludes" => :label_nav_exclude,
      "/projects/a/evmparenthours" => :label_nav_parent_hours,
      "/projects/a/evmbaselinediffdetails" => :indicator_baseline_variance,
      "/projects/a/evmbaselines" => :label_nav_baseline_history,
      "/projects/a/evmreports" => :label_nav_report_list,
      "/projects/a/evmsettings/1/edit" => :label_nav_evm_setting
    }.each do |path, key|
      assert_equal key, EvmBackUrl.screen_name_key(path), path
    end
  end

  def test_the_name_is_found_under_a_relative_url_root
    assert_equal :label_nav_main, EvmBackUrl.screen_name_key("/redmine/projects/a/evms?x=1", "/redmine")
  end

  def test_a_page_that_has_no_name_gives_nil
    ["/issues", "/projects/a/evmbaselines/new", "/projects/a/evmreports/1", "/nothing/here"].each do |path|
      assert_nil EvmBackUrl.screen_name_key(path), path
    end
  end

  # ---- the main page a chain of pages began at -----------------------------

  def test_the_main_page_is_its_own_main_page
    main = "/projects/a/evms?basis_date=2026-01-20"

    assert_equal main, EvmBackUrl.main_of(main)
  end

  def test_the_main_page_is_found_through_the_pages_it_was_opened_from
    main = "/projects/a/evms?basis_date=2026-01-20"
    difference = "/projects/a/evmbaselinediffdetails?baseline_id=3&back_url=#{CGI.escape(main)}"
    list = "/projects/a/evmbaselines?back_url=#{CGI.escape(difference)}"

    assert_equal main, EvmBackUrl.main_of(difference)
    assert_equal main, EvmBackUrl.main_of(list)
  end

  def test_there_is_no_main_page_when_the_chain_did_not_begin_at_one
    ["/projects/a/evmbaselines", "/projects/a/evmbaselines?back_url=#{CGI.escape('/issues')}",
     "/projects/a/evmbaselines?back_url=https%3A%2F%2Fexample.com%2F", nil, ""].each do |path|
      assert_nil EvmBackUrl.main_of(path), path.inspect
    end
  end

  def test_there_is_no_main_page_for_a_path_that_cannot_be_read
    assert_nil EvmBackUrl.main_of("/projects/a/evmbaselines?back_url=/a b")
  end

  def test_the_main_page_is_looked_for_a_few_pages_back_only
    chain = "/projects/a/evms"
    (EvmBackUrl::MAX_CHAIN + 1).times { chain = "/projects/a/evmbaselines?back_url=#{CGI.escape(chain)}" }

    assert_nil EvmBackUrl.main_of(chain)
  end
end
