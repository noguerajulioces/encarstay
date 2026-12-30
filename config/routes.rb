Rails.application.routes.draw do
  # Installable app metadata and offline support.
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  get "tv", to: "tvs#show", as: :tv
  get "tv/status", to: "tvs#status", as: :tv_status

  # --- Public site ---
  # Spanish (the default) lives at the root; English and Portuguese are prefixed
  # (/en, /pt). The optional (:locale) segment is constrained so only those two
  # ever prefix a URL — "es" stays unprefixed.
  scope "(:locale)", locale: /en|pt/ do
    root "home#index"
    get "stay/:token", to: "stays#show", as: :stay

    resource :search, only: :show
    resources :properties, only: %i[ index show ], param: :slug
    resources :events,      only: %i[ index show ], param: :slug
    resources :attractions, only: %i[ index show ], param: :slug, path: "things-to-do"
    resources :posts,       only: %i[ index show ], param: :slug, path: "blog"
    resources :bookings, only: %i[ new create show ], param: :code
    get "my-booking", to: "bookings#show", as: :booking_lookup

    # Post-stay rating. The token is the signed per-booking link mailed to the guest.
    get  "review/:token", to: "reviews#new",    as: :new_review
    post "review/:token", to: "reviews#create", as: :review

    # Newsletter. Double opt-in: the token
    # links land back here in the subscriber's language.
    resource :subscription, only: :create
    get "newsletter/confirm/:token",     to: "subscriptions#confirm",     as: :newsletter_confirm
    get "newsletter/unsubscribe/:token", to: "subscriptions#unsubscribe", as: :newsletter_unsubscribe
    get "newsletter/join/:token",        to: "subscriptions#join",        as: :newsletter_join
  end

  # Outgoing iCal feed consumed by Airbnb ("Import calendar"). Tokenized per property.
  get "calendars/:calendar_token/:slug", to: "calendars#show", as: :calendar_feed, defaults: { format: "ics" }

  # First-party proxy for the self-hosted Plausible tracker (see docs/PLAUSIBLE.md).
  get  "plausible/js/:script", to: "plausible_proxy#script", format: false, constraints: { script: /script(\.[a-z-]+)*\.js/ }
  post "plausible/api/event",  to: "plausible_proxy#event"

  get "sitemap.xml", to: "sitemaps#show", as: :sitemap, defaults: { format: "xml" }

  namespace :harness do
    root "conversations#show"
    resources :credentials, except: :show
    resources :bots, except: %i[ index show ] do
      resource :configuration, only: %i[ edit update ]
    end
    resources :conversations, only: %i[ index show destroy ] do
      post :search, on: :collection
    end
    resources :turns, only: %i[ create show ] do
      post :retry, on: :member
    end
    resources :routines do
      resource :pause, only: %i[ create destroy ]
      resource :run, only: :create
    end
    resource :budget, only: %i[ edit update ]
    resource :plausible, only: %i[ new create destroy ], controller: "plausible_connections"
    resource :search_console, only: %i[ create destroy ], controller: "search_console_connections"
    get "search_console/callback", to: "search_console_connections#callback", as: :search_console_callback
    resource :inbox, only: :show
    resources :proposals, only: [] do
      resource :draft, only: :create
      resource :publication, only: :create
      resource :dismissal, only: %i[ create destroy ]
    end
  end

  # --- Admin panel ---
  namespace :admin do
    root "dashboard#show"
    resource :notification_read, only: %i[ create destroy ]
    resources :screens, only: %i[ index show create update destroy ] do
      resource :refresh, only: :create
    end
    resources :reservations, only: :index
    resource :income, only: %i[ show update ], controller: "income"
    resources :integrations, only: :index
    resource :uiarc, only: :show, controller: "uiarc" do
      member do
        get :preview
        get :licenses
        get "thumbnails/:theme", action: :thumbnails, as: :thumbnails, format: false
      end
    end
    if Rails.env.development? || Rails.env.test?
      resource :airbnb_preview, only: %i[ show create destroy ] do
        get :tv
      end
    end
    resource :gmail, only: %i[ create destroy ], controller: "gmail_connections"
    get "gmail/callback", to: "gmail_connections#callback", as: :gmail_callback
    resource :gmail_sync, only: :create
    resource :session, only: %i[ new create destroy ]

    resources :bookings, only: %i[ index show ], constraints: { id: /\d+/ }

    resources :properties do
      resource :airbnb_cover, only: %i[ show create ]
      resources :stay_sections, except: :show
      resource :guide_link, only: :create
      resources :photos, only: :destroy
      resources :reviews, except: :show do
        resource :approval, only: :create, module: :reviews
      end
      resources :calendar_sources, only: %i[ create update destroy ] do
        resource :sync, only: :create
      end
    end

    resources :guide_entries, except: :show do
      resources :property_recommendations, only: %i[ create destroy ]
    end
    resources :posts, except: :show
    resources :categories, except: :show

    resources :blocks, only: %i[ create destroy ]
    resource :calendar, only: :show, controller: "calendar"

    resources :subscribers, only: %i[ index destroy ]
    resource :guest_invitations, only: :create
    resources :campaigns do
      post :deliver, on: :member
    end
    resources :users, except: :show
    get "settings/edit", to: redirect("/admin/integrations")
  end

  # Preview emails sent in development at /letter_opener (gem is development-only).
  if Rails.env.development?
    mount LetterOpenerWeb::Engine, at: "/letter_opener"
  end

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check
end
