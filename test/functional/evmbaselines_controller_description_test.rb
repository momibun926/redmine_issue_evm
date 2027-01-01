require File.expand_path("evm_functional_test_helper", __dir__)

# The list of baselines shows the description as plain text, so that a heading or a table of
# a description does not make its row higher than the others.
class EvmbaselinesDescriptionColumnTest < Redmine::ControllerTest
  tests EvmbaselinesController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    @baseline = create_baseline("baseline", Time.utc(2026, 1, 1), [])
  end

  def test_textile_is_shown_without_its_formatting
    description = "h2. Reason\n\nThe *scope* grew.\n\n* A & B\n\n<script>alert(1)</script>"

    assert_equal "Reason The scope grew. A & B <script>alert(1)</script>", cell_of(description, "textile")
    assert_select "td.description h2, td.description strong, td.description ul, td.description script, td.description a", 0
  end

  def test_common_mark_is_shown_without_its_formatting
    description = "## Reason\n\nThe **scope** grew.\nSee [the ticket](https://example.com).\n\n| a | b |\n|---|---|\n| 1 | 2 |"

    assert_equal "Reason The scope grew. See the ticket. a b 1 2", cell_of(description, "common_mark")
    assert_select "td.description h2, td.description strong, td.description table, td.description a", 0
  end

  def test_the_links_of_a_collapsed_block_are_left_out
    assert_equal "Before Hidden", cell_of("Before\n\n{{collapse\nHidden\n}}", "textile")
  end

  def test_an_image_is_shown_as_its_name
    assert_equal "plan.png", cell_of("!plan.png!", "textile")
    assert_equal "Before the plan after", cell_of("Before ![the plan](plan.png) after", "common_mark")
    assert_select "td.description img", 0
  end

  def test_a_long_description_is_cut
    assert_equal "#{'a' * 197}...", cell_of("a" * 300, "textile")
  end

  private

  # The text of the description cell of the list
  def cell_of(description, formatting)
    @baseline.update!(description: description)
    with_settings text_formatting: formatting do
      get :index, params: { project_id: @project.id }
    end
    assert_response :success
    css_select("td.description div.evm-one-line").text
  end
end
