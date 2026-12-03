Rails.application.routes.draw do
  root "payments#index"
  post "/payments/auth", to: "payments#authenticate", as: :payments_auth
  post "/Response", to: "payments#atom_response", as: :atom_response
end
