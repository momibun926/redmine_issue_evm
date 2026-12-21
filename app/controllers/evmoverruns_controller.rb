# Overrun issues controller.
# This controller provides the page of the issues with more spent time until
# the basis date than their estimate, the overruns that the total of CV can
# hide: the finished ones and the ones not finished yet. The rows of the
# card of CV link here (see EvmRiskIssuesController).
#
class EvmoverrunsController < EvmRiskIssuesController
  # menu
  menu_item :issuevm

  # index of the two lists.
  #
  def index
    build_hidden_risks
    @risk_issues = risk_issues(EvmHiddenRisks::GROUPS_OF[:cv])
  end
end
