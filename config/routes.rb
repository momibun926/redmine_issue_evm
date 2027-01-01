# routing
Rails.application.routes.draw do
  # only: [] adds no route for the projects themselves (Redmine defines them)
  resources :projects, only: [] do
    resources :evms, :evmassignees, :evmversions, :evmtrackers, :evmparentissues, :evmexcludes,
              :evmincompletes, :evmoverruns, :evmparenthours, :evmbaselinediffdetails, only: :index
    resources :evmbaselines, :evmreports
    resources :evmsettings, only: %i[new create edit update]
  end
end
