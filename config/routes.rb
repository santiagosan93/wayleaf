Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "library#show"

  get "sign_in", to: "sessions#new"
  get "auth/google_oauth2/callback", to: "sessions#create"
  get "auth/failure", to: "sessions#failure"
  delete "sign_out", to: "sessions#destroy"
end
