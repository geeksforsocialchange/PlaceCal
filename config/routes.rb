# frozen_string_literal: true

# config/routes.rb
Rails.application.routes.draw do
  # Deployed environments name their own apex, so a forged Host header cannot
  # choose a redirect target; dev and test keep the request's host.
  apex_redirect = lambda do |label|
    redirect do |_params, request|
      if Rails.env.local?
        "#{request.protocol}#{request.host.delete_prefix("#{label}.")}#{request.port_string}#{request.fullpath}"
      else
        "#{Site::DIRECTORY_URL}#{request.fullpath}"
      end
    end
  end
  join_url = lambda do |request|
    if Rails.env.local?
      "#{request.protocol}#{Site::JOIN_SUBDOMAIN}.#{request.domain}#{request.port_string}"
    else
      Site::DIRECTORY_URL.sub('://', "://#{Site::JOIN_SUBDOMAIN}.")
    end
  end

  # ============================================================
  # Infrastructure
  # ============================================================
  get 'up', to: proc { [200, {}, ['OK']] }

  devise_for :users,
             controllers: {
               invitations: 'users/invitations',
               sessions: 'users/sessions',
               passwords: 'users/passwords'
             }

  # ============================================================
  # Admin (admin.lvh.me / admin.placecal.org)
  # ============================================================
  scope module: :admin, as: :admin, constraints: { subdomain: 'admin' } do
    resources :articles, except: [:show]
    resources :calendars do
      collection do
        post :test_source
        get :resolve_source
        get :sources
      end
      member do
        post :import
        get :import_status
      end
    end
    resources :events, only: [:show] do
      collection do
        get :lookup
      end
    end
    resources :neighbourhoods do
      collection do
        get :children
        get :hierarchy
      end
    end
    resources :partners do
      collection do
        get :lookup_name
      end
      member do
        delete :clear_address
        post :send_verification_invite
      end
    end
    resources :partnerships do
      resources :broadcasts, only: %i[index new create], controller: 'partnership_broadcasts'
    end
    resources :sites
    resources :supporters
    resources :tags
    resources :users, except: [:show] do
      collection do
        get :lookup_email
      end
      member do
        patch :update_profile
        post :send_login_help
      end
    end

    get 'icons', to: 'pages#icons', as: :icons
    resources :jobs, only: %i[index destroy] do
      member { post :retry }
    end
    resources :import_runs, only: %i[index show]
    get 'change_log', to: 'change_log#index', as: :change_log
    get 'profile', to: 'users#profile', as: :profile

    root 'pages#home'
  end

  # robots.txt is intentionally served on every host (the admin subdomain
  # returns a disallow-all), so it must be matched before the admin redirect
  # below. Other technical routes (sitemaps, graphql) are fine to redirect.
  get '/robots.txt', to: 'pages#robots'
  get IndexNowSubmission::KEY_PATH, to: 'pages#index_now_key'

  # The admin subdomain has no Site row and is not the nationwide directory.
  # Public routes carry no subdomain constraint, so any path that isn't an
  # admin route (e.g. /events, /news, /places) would otherwise fall through to
  # the public controllers, which assume a current_site and raise on the
  # site-less admin host (#3267). Bounce those requests to the apex instead.
  match '*path', via: :all, constraints: { subdomain: Site::ADMIN_SUBDOMAIN },
                 to: apex_redirect.call(Site::ADMIN_SUBDOMAIN)

  # ============================================================
  # Join marketing site (join.placecal.org, #3163)
  # ============================================================
  # Replaces the old apex audience pages, whose URLs redirect here.
  constraints(subdomain: Site::JOIN_SUBDOMAIN) do
    scope as: :join, module: :join, controller: :pages do
      get '/', action: :home, as: :root
      get 'who-its-for', action: :audiences, as: :audiences
      get 'who-its-for/:slug', action: :audience, as: :audience
      get 'features', action: :features, as: :features
      get 'our-story', action: :our_story, as: :our_story
      get 'pricing', action: :pricing, as: :pricing
      get 'book-a-demo', action: :demo, as: :demo
      post 'book-a-demo', action: :demo_create
    end
  end

  # Anything else on the join subdomain bounces to the apex, mirroring the
  # admin catch-all above.
  match '*path', via: :all, constraints: { subdomain: Site::JOIN_SUBDOMAIN },
                 to: apex_redirect.call(Site::JOIN_SUBDOMAIN)

  # ============================================================
  # Public site
  # ============================================================

  # Local site homepages must match before the default root
  constraints(Sites::Local) do
    get '/', to: 'sites#index'
  end

  root 'pages#home'

  ymd = { year: /\d{4}/,
          month: /\d{1,2}/,
          day: /\d{1,2}/ }

  # Open Graph share card images (#2077)
  get '/opengraph.png', to: 'og_images#default', as: :og_image
  get '/opengraph/:page.png', to: 'og_images#page', as: :page_og_image, constraints: { page: /[a-z_]+/ }
  get '/events/:id/opengraph.png', to: 'og_images#event', as: :event_og_image
  get '/partners/:id/opengraph.png', to: 'og_images#partner', as: :partner_og_image
  get '/partnerships/:id/opengraph.png', to: 'og_images#partnership', as: :partnership_og_image

  # Events
  resources :events, only: %i[index show]
  get '/events/:year/:month/:day', to: 'events#index', constraints: ymd, as: :events_by_date

  # Partners
  resources :partners, only: %i[index show]
  resources :partnerships, only: %i[index show]
  get '/partners/:id/events', to: 'partners#show'
  get '/partners/:id/events/:year/:month/:day', to: 'partners#show', constraints: ymd
  get '/places', to: 'partners#index'

  # News
  resources :news, only: %i[index show]

  # Static pages (also listed in SitemapsController#build_pages — update both)
  get 'get-in-touch', to: 'joins#new'
  post 'get-in-touch', to: 'joins#create'
  get 'privacy', to: 'pages#privacy'
  get 'terms-of-use', to: 'pages#terms_of_use'
  get 'sustainability', to: 'pages#sustainability'
  get 'accessibility', to: 'pages#accessibility'

  # Signed, no-login email preferences (not in the sitemap: token-gated)
  get 'email-preferences', to: 'email_preferences#show', as: :email_preferences
  patch 'email-preferences', to: 'email_preferences#update'
  post 'email-preferences/unsubscribe', to: 'email_preferences#one_click_unsubscribe',
                                        as: :email_preferences_unsubscribe

  # Signed, no-login "confirm everything is up to date" landing (digest button)
  get 'confirm-partner-info', to: 'partner_info_confirmations#show', as: :partner_info_confirmation
  post 'confirm-partner-info', to: 'partner_info_confirmations#create'

  # Signed, no-login partner verification landing (verify-before-visible)
  get 'verify-partner', to: 'partner_verifications#show', as: :partner_verification
  post 'verify-partner', to: 'partner_verifications#create'

  # ============================================================
  # Legacy & deprecated
  # ============================================================

  # Common alias for /get-in-touch (used by external sites)
  get '/join-us', to: redirect('/get-in-touch', status: 301)

  # Legacy routes from when some Partners were Places
  get '/places/:id', to: 'partners#show'
  get '/places/:id/events', to: 'partners#show'
  get '/places/:id/events/:year/:month/:day', to: 'partners#show', constraints: ymd

  get 'our-story', to: 'pages#our_story'

  # Retired pages. The pitches redirect temporarily while the join site is a draft.
  get 'find-placecal', to: redirect('/partnerships')
  %w[community-groups metropolitan-areas vcses housing-providers
     social-prescribers culture-tourism].each do |audience_slug|
    get audience_slug, to: redirect(status: 302) { |_params, request|
      "#{join_url.call(request)}/who-its-for/#{audience_slug}"
    }
  end

  # ============================================================
  # Technical (SEO, API, dev tools)
  # ============================================================
  get '/sitemap.xml', to: 'sitemaps#index', defaults: { format: :xml }
  get '/sitemap/partners.xml', to: 'sitemaps#partners', defaults: { format: :xml }
  get '/sitemap/events.xml', to: 'sitemaps#events', defaults: { format: :xml }
  get '/sitemap/partnerships.xml', to: 'sitemaps#partnerships', defaults: { format: :xml }
  get '/sitemap/pages.xml', to: 'sitemaps#pages', defaults: { format: :xml }

  get '/manifest.webmanifest', to: 'manifests#show', defaults: { format: :webmanifest }

  get '/api/v1/graphql', to: 'graphql#execute'
  post '/api/v1/graphql', to: 'graphql#execute'
  get '/api/v1/calendar_sources', to: 'calendar_sources#index', defaults: { format: :json }
  # A person opening the MCP address in a browser gets a page; MCP clients don't ask for HTML
  get '/mcp', to: 'pages#mcp', format: false, constraints: ->(req) { req.headers['Accept'].to_s.include?('text/html') }
  match '/mcp', to: ->(env) { PlacecalMcp.call(env) }, via: %i[get post delete], format: false

  mount GraphiQL::Rails::Engine, at: '/graphiql', graphql_path: '/api/v1/graphql' if Rails.env.development?
  # Lookbook auto-mounts at /lookbook in development
end
