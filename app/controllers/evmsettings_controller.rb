# setting controller: the EVM setting of the project (one for each project).
class EvmsettingsController < BaseevmController
  # menu
  menu_item :issuevm
  # Permission: manage_evmsettings (init.rb)
  before_action :authorize
  # A project has at most one setting: edit it when it exists, create it
  # when it does not, whichever URL is opened.
  before_action :redirect_to_new_without_setting, only: %i[edit update]
  before_action :redirect_to_edit_with_setting, only: %i[new create]
  # New setting
  #
  def new
    @evm_settings = Evmsetting.new
  end

  # Edit setting
  #
  def edit
    @evm_settings = @evm_setting
    # find_by, not find: the user who last saved the setting may have been
    # deleted (Redmine does not reassign plugin tables), and the page must
    # still open.
    @update_user = User.find_by(id: @evm_settings.user_id)&.name
  end

  # Create evm setting
  #
  def create
    @evm_settings = Evmsetting.new(evm_setting_params)
    @evm_settings.project_id = @project.id
    @evm_settings.user_id = User.current.id
    # Save
    if @evm_settings.save
      redirect_to(evm_back_url || project_evms_path)
    else
      render :new
    end
  end

  # Update setting
  #
  def update
    @evm_settings = @evm_setting
    # The updater is saved together with the values.
    @evm_settings.assign_attributes(evm_setting_params)
    record_updating_user
    if @evm_settings.save
      redirect_to(evm_back_url || project_evms_path)
    else
      render :edit
    end
  end

  private

  # Attributes of the setting that the form can change
  PERMITTED_ATTRIBUTES = %i[view_forecast
                            view_performance
                            view_issuelist
                            basis_hours
                            etc_method
                            exclude_holidays
                            region
                            threshold_spi
                            threshold_cpi
                            threshold_cr
                            threshold_sv
                            threshold_cv
                            caution_sv
                            caution_cv
                            caution_spi
                            caution_cpi
                            caution_cr
                            color_scheme
                            display_unit].freeze
  private_constant :PERMITTED_ATTRIBUTES

  # Go to the new setting when the project has none yet.
  # The setting of the project is read by BaseevmController#find_common_setting.
  def redirect_to_new_without_setting
    redirect_to new_project_evmsetting_path(@project) if @evm_setting.blank?
  end

  # Go to the setting of the project when it has one already.
  def redirect_to_edit_with_setting
    redirect_to edit_project_evmsetting_path(@project, @evm_setting) if @evm_setting.present?
  end

  # Record the current user as the one who updated the setting.
  def record_updating_user
    @evm_settings.user_id = User.current.id
    @update_user = User.current.name
  end

  # Strong parameter
  #
  def evm_setting_params
    params.expect(evmsetting: [*PERMITTED_ATTRIBUTES])
  end
end
