# Incomplete issues controller.
# This controller provides the page of the issues not started or not
# finished on the basis date, the delays that the total of SV can hide:
# the issues due before the basis date and not finished, and the issues
# past their start date but not started. The rows of the card of SV link
# here (see EvmRiskIssuesController).
#
class EvmincompletesController < EvmRiskIssuesController
  # menu
  menu_item :issuevm

  # index of the two lists: the oldest due date (start date) first.
  #
  def index
    build_hidden_risks
    @risk_issues = risk_issues(EvmHiddenRisks::GROUPS_OF[:sv])
  end
end
