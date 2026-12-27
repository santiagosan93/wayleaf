Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "library#show"

  get "sign_in", to: "sessions#new"
  get "auth/google_oauth2/callback", to: "sessions#create"
  get "auth/failure", to: "sessions#failure"
  delete "sign_out", to: "sessions#destroy"

  resources :books, only: %i[ new create ] do
    resources :chapters, only: :index
    resource :chapter_approval, only: :create
  end

  resources :grown_up_books, only: %i[ show create destroy ] do
    resources :reading_groups, only: %i[ new create ]
  end

  resources :reading_groups, only: %i[ show edit update destroy ] do
    resources :sections, only: :update, controller: "reading_group_sections"
    resource :chapter_list, only: :show, controller: "reading_group_chapter_lists"

    resources :pictures, only: :update, controller: "reading_group_pictures" do
      resource :retry, only: :create, controller: "picture_retries"
    end

    resources :chapters, only: [] do
      resource :pack, only: %i[ show create ] do
        resource :pdf, only: :show, controller: "pack_pdfs"
        resource :left_out_pictures, only: :update
      end
    end
  end

  resource :settings, only: %i[ show update ]
end
