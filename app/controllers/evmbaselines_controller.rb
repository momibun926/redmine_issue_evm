# Baseline controller.
# This controller provides the baseline pages.
#
# 1. index, new, show, edit, update, create, destroy
#
class EvmbaselinesController < BaseevmController
  # menu
  menu_item :issuevm
  # Permissions: view_evmbaselines / manage_evmbaselines (init.rb)
  before_action :authorize
  # The baseline of the project in the URL: one of another project is not found
  before_action :find_baseline, only: %i[show edit update destroy]
  # display baseline list
  #
  def index
    @evm_baselines = Evmbaseline.newest_first(@project)
  end

  # View of Baseline
  #
  def show; end

  # Form of a new baseline, with the dates and BAC of the project now
  #
  def new
    @evm_baselines = Evmbaseline.new
    @evm_baselines.based_on = Time.zone.today
    assign_new_form_values
  end

  # Edit view of Baseline
  #
  def edit; end

  # Create baseline
  #
  def create
    @evm_baselines = new_baseline
    # Save, and the earlier baselines are old from now on
    if save_current_baseline(@evm_baselines)
      redirect_to_list(l(:notice_successful_create), @evm_baselines)
    else
      assign_new_form_values
      render :new
    end
  end

  # Update baseline
  #
  def update
    if @evm_baselines.update(evm_baseline_params)
      redirect_to_list(l(:notice_successful_update), @evm_baselines)
    else
      render :edit
    end
  end

  # Delete baseline
  #
  def destroy
    @evm_baselines.destroy
    # update status: the newest of the rest becomes current
    mark_baselines_old
    promote_latest_baseline
    redirect_to_list(l(:notice_successful_delete))
  end

  private

  # Go to the list of the baselines after a change, with the message. The list goes
  # back to the main page the chain of pages began at, whatever this page was opened
  # from (the difference from the baseline, the list itself).
  #
  # @param [String] notice the message
  # @param [Evmbaseline, nil] saved the baseline that was saved: its row is shown in the list
  def redirect_to_list(notice, saved = nil)
    flash.update(notice: notice, evm_highlight_id: saved&.id)
    redirect_to({ action: :index, back_url: evm_main_back_url }.compact)
  end

  # Find the baseline of the request in the project of the URL (not found when it belongs to
  # another project, as when there is no such baseline).
  #
  def find_baseline
    @evm_baselines = Evmbaseline.find_by(id: params[:id], project_id: @project.id)
    render_404 unless @evm_baselines
  end

  # New baseline of the project, by the current user.
  #
  # @return [Evmbaseline] new baseline (state: current), without issues. It is not saved.
  def new_baseline
    evm_baselines = Evmbaseline.new(evm_baseline_params)
    evm_baselines.project_id = @project.id
    evm_baselines.state = l(:label_current_baseline)
    evm_baselines.author_id = User.current.id
    evm_baselines.updated_on = Time.now.utc
    evm_baselines
  end

  # Save a copy of the start date, due date and estimated hours of each issue
  # of the project in the baseline, in one INSERT.
  #
  # @param [Evmbaseline] evm_baselines saved baseline
  def insert_baseline_issues(evm_baselines)
    issues = evm_issues(@project).to_a
    return if issues.empty?

    version_dates = Version.where(id: issues.filter_map(&:fixed_version_id)).pluck(:id, :effective_date).to_h
    EvmbaselineIssue.insert_all(issues.map { |issue| baseline_issue_row(evm_baselines, issue, version_dates) })
  end

  # Copy of the plan of an issue.
  #
  # @param [Evmbaseline] evm_baselines baseline
  # @param [Issue] issue target issue. When it has no due date, the due date of its version is used.
  # @param [Hash{Integer => Date}] version_dates due date of each version
  # @return [Hash] attributes of a baseline issue
  def baseline_issue_row(evm_baselines, issue, version_dates)
    { evmbaseline_id: evm_baselines.id,
      issue_id: issue.id,
      start_date: issue.start_date,
      due_date: issue.due_date || version_dates[issue.fixed_version_id],
      estimated_hours: issue.estimated_hours,
      leaf: issue.leaf? }
  end

  # Latest due date of the versions of the issues. It is the due date of an
  # issue that has no due date of its own (see baseline_issue_row).
  #
  # @param [ActiveRecord::Relation] issues issues of the project
  # @return [Date, nil] nil when no issue has a version with a due date
  def version_due_date(issues)
    Version.where(id: issues.select(:fixed_version_id)).maximum(:effective_date)
  end

  # Dates and hours of the project's issues, shown in the form of a new baseline
  # (@start_date, @due_date and @bac).
  def assign_new_form_values
    issues = evm_issues(@project)
    @start_date = issues.minimum(:start_date)
    @due_date = issues.maximum(:due_date) || version_due_date(issues)
    @bac = issues.sum(:estimated_hours).to_f
  end

  # Save the baseline as the current one; the other baselines of the project become old.
  # When it cannot be saved (e.g. no subject), the baselines are left as they were.
  #
  # @param [Evmbaseline] evm_baselines new baseline
  # @return [Boolean] true if it was saved
  def save_current_baseline(evm_baselines)
    Evmbaseline.transaction do
      saved = evm_baselines.save
      if saved
        insert_baseline_issues(evm_baselines)
        mark_baselines_old(except: evm_baselines)
      end
      saved
    end
  end

  # Mark the baselines of the project as old.
  #
  # @param [Evmbaseline, nil] except baseline that is kept as it is
  def mark_baselines_old(except: nil)
    baselines = Evmbaseline.where(project_id: @project.id)
    baselines = baselines.where.not(id: except.id) if except
    baselines.update_all(state: l(:label_old_baseline))
  end

  # Mark the newest baseline of the project as current.
  def promote_latest_baseline
    evm_baselines = Evmbaseline.latest_of(@project)
    return if evm_baselines.blank?

    evm_baselines.state = l(:label_current_baseline)
    evm_baselines.save
  end

  # Strong parameter
  #
  def evm_baseline_params
    params.expect(evmbaseline: %i[subject description based_on])
  end
end
