# Exclude EVM controller.
# This controller provide exclude evm view.
#
# 1. Exclude issue of calculation EVM
#
class EvmexcludesController < BaseevmController
  # menu
  menu_item :issuevm
  # Permission: view_evms (init.rb), same as the main EVM page
  before_action :authorize
  # index for exclude issues EVM view.
  #
  def index
    # View options
    @cfg_param[:basis_date] = basis_date_or_today
    @exclude_issues = excluded_issues(@project)
  end
end
