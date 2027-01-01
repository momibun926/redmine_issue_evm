# routing
Rails.application.routes.draw do
  # only: [] adds no route for the projects themselves (Redmine defines them)
  resources :projects, only: [] do
    resources :evms, :evmassignees, :evmversions, :evmtrackers, :evmparentissues, :evmexcludes,
              :evmincompletes, :evmoverruns, :evmparenthours, :evmbaselinediffdetails, only: :index
    resources :evmbaselines, :evmreports do
      post :preview, on: :collection
    end
    resources :evmsettings, only: %i[new create edit update]
  end

  # The page of a record, for the pages of Redmine that link to the record of attached files
  resolve("Evmbaseline") do |baseline|
    { controller: "evmbaselines", action: "show", project_id: baseline.project_id, id: baseline.id }
  end
  resolve("ProjectEvmreport") do |report|
    { controller: "evmreports", action: "show", project_id: report.project_id, id: report.id }
  end
end
