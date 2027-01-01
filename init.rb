require "redmine"
require "holidays"

# for search and activity page
Redmine::Activity.register "evmbaseline", plugin: :redmine_issue_evm
Redmine::Activity.register "project_evmreport", plugin: :redmine_issue_evm
Redmine::Search.available_search_types << "evmbaselines"
Redmine::Search.available_search_types << "project_evmreports"

# delete the plugin's records together with the project
Project.include EvmProjectPatch unless Project.include?(EvmProjectPatch)

# Redmine registers a hook listener when its class is loaded, and the classes of lib/ are loaded
# when they are first used: nothing else uses this one, so it is loaded here (it adds the style
# sheet to every page and the EVM box to the overview page of a project).
EvmHookViewListener.instance
# the EVM box of the overview page colors its cells as the table of the main page does
ProjectsController.helper :evm_card

# module define
Redmine::Plugin.register :redmine_issue_evm do
  name "Redmine Issue Evm plugin"
  author "Hajime Nakagama"
  description "Earned value management calculation plugin."
  version "7.0.8"
  url "https://github.com/momibun926/redmine_issue_evm"
  author_url "https://github.com/momibun926"
  requires_redmine version_or_higher: "7.0.0"
  # the records that can have attached files (routes of the attachments of Redmine)
  attachment_object_type Evmbaseline, ProjectEvmreport
  project_module :Issuevm do
    # The permissions to view are "read" ones: Redmine keeps their pages open in a closed
    # project, and refuses the others there.
    # The braces matter: without them, `require: :member` would become part
    # of the actions hash instead of the options.
    permission :view_evms,
               { evms: :index,
                 evmassignees: :index,
                 evmversions: :index,
                 evmtrackers: :index,
                 evmparentissues: :index,
                 evmexcludes: :index,
                 evmincompletes: :index,
                 evmoverruns: :index,
                 evmparenthours: :index,
                 evmbaselinediffdetails: :index },
               require: :member,
               read: true
    permission :manage_evmbaselines,
               { evmbaselines: %i[edit destroy new create update index show preview], attachments: :upload },
               require: :member
    permission :view_evmbaselines,
               { evmbaselines: %i[index show] },
               read: true
    permission :manage_evmsettings,
               { evmsettings: %i[new edit update create] },
               require: :member
    permission :manage_project_evmreports,
               { evmreports: %i[edit destroy new create update index show preview], attachments: :upload },
               require: :member
    permission :view_project_evmreports,
               { evmreports: %i[index show] },
               read: true
  end

  # menu
  menu :project_menu, :issuevm, { controller: :evms, action: :index },
       caption: :tab_display_name, param: :project_id
end
