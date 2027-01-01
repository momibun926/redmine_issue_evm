# The attached files (images in the text) of the baselines and the reports, with the files of
# Redmine (acts_as_attachable). Those who can see a record can see its files, and those who
# can manage the records can add and delete them.
module EvmAttachable
  extend ActiveSupport::Concern

  class_methods do
    # @param [String] controller controller of the pages of the records
    # @param [Symbol] manage_permission permission to add, change and delete the files
    def evm_acts_as_attachable(controller, manage_permission)
      # The view permission is given as the page of a record: the permission to view and the
      # one to manage both allow it (init.rb).
      acts_as_attachable view_permission: { controller: controller, action: :show },
                         edit_permission: manage_permission,
                         delete_permission: manage_permission
    end
  end

  # Whether the user may see the record. Redmine asks this before it lists the files of a
  # record (AttachmentsController).
  #
  # @param [User] user user
  # @return [Boolean]
  def visible?(user = User.current)
    user.allowed_to?(self.class.attachable_options[:view_permission], project)
  end
end
