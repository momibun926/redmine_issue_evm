# View Listener: adds the style sheet of the plugin to every page and the
# EVM box to the overview page of a project (loaded from init.rb).
#
class EvmHookViewListener < Redmine::Hook::ViewListener
  include IssueDataFetcher
  include ProjectEvmBuilder
  include EvmSettingParamBuilder

  # BaselineDataFetcher and CalculateEvmLogic are not included here -- see
  # BaseevmController for why (the same reasoning applies to this class).

  # plugin's css use all pages
  render_on :view_layouts_base_html_head,
            inline: "<%= stylesheet_link_tag 'issue_evm', :plugin => :redmine_issue_evm %>"

  # View hooks
  # view_projects_show_left
  #
  # Display EVM on overview page, calculated with the latest baseline. Only
  # those who can view the EVM of the project (the permission view_evms, with
  # the module of the project enabled) get the box.
  #
  # @param [Hash] context context of the hook (:project, :controller, ...)
  # @return [String] HTML of the partial hooks/view_projects_show_left, empty without the permission
  def view_projects_show_left(context)
    return "" unless User.current.allowed_to?(:view_evms, context[:project])

    evm_setting = Evmsetting.find_by(project_id: context[:project].id)
    locals = evm_setting.present? ? overview_locals(context[:project], evm_setting) : {}
    # render partial view
    context[:controller].send(:render_to_string,
                              partial: "hooks/view_projects_show_left",
                              locals: { project: context[:project],
                                        evm: locals[:evm],
                                        cfg_param: locals[:cfg_param],
                                        working_hours: locals[:working_hours],
                                        baseline_subject: locals[:baseline_subject] })
  end

  private

  # Locals of the overview partial, when the project has the EVM setting.
  #
  # @param [Project] project target project
  # @param [Evmsetting] evm_setting the project's EVM plugin settings record
  # @return [Hash] evm, cfg_param, working_hours and baseline_subject
  def overview_locals(project, evm_setting)
    # same shape as BaseevmController#find_common_setting, so the numbers
    # this widget shows can't silently drift from the main EVM page's
    # (see EvmSettingParamBuilder)
    cfg_param = cfg_param_from_setting(evm_setting)
    cfg_param[:basis_date] = User.current.time_to_date(Time.current)
    # baseline
    baseline = BaselineDataFetcher.selectable_baseline_list(project).presence&.first
    cfg_param[:baseline_id] = baseline.id if baseline
    # calculate EVM (shared with EvmsController, see ProjectEvmBuilder)
    { evm: build_project_evm(project, cfg_param),
      cfg_param: cfg_param,
      working_hours: evm_setting.basis_hours,
      baseline_subject: baseline&.subject }
  end
end
