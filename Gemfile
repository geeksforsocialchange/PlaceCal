# frozen_string_literal: true

# Gems are pinned to exact versions so Renovate's 7-day wait holds (renovate.json).
source 'https://gem.coop'

# Core
gem 'json', '3.3.2'               # Major bumps change parser defaults (3.0 rejects duplicate keys), so renovate.json holds it below 4.
gem 'kamal', '2.13.0'             # Container deployment
gem 'pg', '1.7.1'                 # PostgreSQL database adapter
gem 'puma', '8.2.0'               # Web server
gem 'rails', '8.1.4.1'            # Web framework

# Frontend
gem 'importmap-rails', '2.2.3'    # ES module imports without bundling
gem 'propshaft', '1.3.2'          # Asset pipeline (replaces sprockets-rails)
gem 'stimulus-rails', '1.3.4'     # Stimulus JS controllers
gem 'turbo-rails', '2.0.23'       # Turbo Drive/Frames/Streams

# Calendar importers
gem 'httparty', '0.25.1'          # HTTP requests for feed fetching
gem 'icalendar', '2.14.0'         # ICS feed parsing
gem 'icalendar-recurrence', '1.2.1' # Recurring event expansion
gem 'json-ld', '3.3.2'            # Schema.org structured data parsing

# Data and UI
gem 'ajax-datatables-rails', '1.6.0' # Server-side datatable rendering
gem 'ancestry', '5.1.0'           # Neighbourhood tree hierarchy
gem 'carrierwave', '3.1.5'        # File uploads (logos, hero images)
gem 'friendly_id', '5.7.0'        # Human-readable URL slugs
gem 'groupdate', '6.8.0'          # Group events by day/week/month
gem 'image_processing', '2.3.1'   # Image resizing for uploads
gem 'inline_svg', '1.10.0'        # Inlines SVGs into markup. Used in SvgImagesHelper
gem 'kramdown', '2.6.1'           # Markdown to HTML rendering
gem 'literal', '1.9.0'            # Typed properties for Phlex components
gem 'mini_magick', '5.4.1', require: false # ImageMagick backend for CarrierWave uploads (soft dep of image_processing 2)
gem 'net-http', '0.11.1'          # CarrierWave refuses to download with the older version Ruby ships
gem 'pagy', '43.8.9'              # Lightweight pagination
gem 'phlex-rails', '2.4.0'        # Ruby-native view components
gem 'ruby-vips', '2.3.0', require: false # libvips backend for ActiveStorage variants and OG image rendering (soft dep of image_processing 2)
gem 'simple_form', '5.4.1'        # Form builder
gem 'strict_ivars', '1.0.2', require: false # Catch undefined instance variable reads

# Auth and permissions
gem 'devise', '5.0.4'             # User authentication
gem 'devise_invitable', '2.0.14'  # User invitation emails
gem 'pundit', '2.5.2'             # Authorization policies

# Geolocation
gem 'geocoder', '1.8.7'           # Postcode to lat/lon via postcodes.io
gem 'uk_postcode', '2.1.8'        # UK postcode validation and parsing

# API
gem 'graphql', '2.6.16'           # GraphQL API
gem 'mcp', '1.14.0'               # MCP server for AI assistants (/mcp)
gem 'rack-attack', '6.8.0'        # API rate limiting and throttling
gem 'rack-cors', '3.0.0', require: 'rack/cors' # Cross-origin request support

# Background jobs
gem 'solid_queue', '1.7.2'        # Background jobs (calendar imports, mail) and recurring tasks

# Utilities
gem 'appsignal', '5.0.7'          # Error tracking and performance monitoring
gem 'auto_strip_attributes', '3.0.0' # Strip whitespace from model attributes
gem 'bootsnap', '1.27.1', require: false # Boot time optimisation
gem 'csv', '3.3.7'                # CSV parsing (neighbourhood data imports)
gem 'enumerize', '3.0.0'          # Enumerated attributes (site theme, badge zoom)
gem 'invisible_captcha', '2.3.0'  # Spam protection on contact form
gem 'paper_trail', '17.0.0'       # Event version tracking and audit log
gem 'solid_cache', '1.0.10'       # Rails.cache backed by Postgres in staging and production
gem 'strong_migrations', '3.0.0'  # Catch unsafe migrations before they reach production

# Installation-specific extensions for placecal.org (see doc/extensions.md).
# Not part of core: a self-hosted PlaceCal can delete this whole block. Each
# extension is a Rails engine that registers a theme; it ships its CSS
# prebuilt, so the Dockerfile needs no extra build step. Bump the tag to
# release a new version of an extension.
group :extensions do
  gem 'placecal-theme-mossley', github: 'geeksforsocialchange/placecal-theme-mossley', tag: 'v0.1.11'
  gem 'placecal-theme-transdimension', github: 'geeksforsocialchange/placecal-theme-transdimension', tag: 'v0.7.26'
end

group :development, :test do
  gem 'byebug', '13.0.0'          # Debugger
  gem 'dotenv-rails', '3.2.0'     # Load .env files
  gem 'i18n-tasks', '1.2.1', require: false # Find missing/unused locale keys (CLI + guard spec)
  gem 'lookbook', '3.0.0.alpha.2' # Component previews; in test too so a spec renders every one
end

group :development do
  gem 'annotaterb', '4.26.0'      # Annotate models/specs with schema (run: annotaterb models)
  gem 'better_errors', '2.10.1'   # Better error pages
  gem 'binding_of_caller', '2.0.0' # REPL in error pages
  gem 'brakeman', '8.1.1'         # Static security analysis
  gem 'bullet', '8.3.1'           # Detect N+1 queries and missing eager loading
  gem 'database_consistency', '3.1.4', require: false # Schema validation
  gem 'foreman', '0.90.0'         # Process manager (Procfile.dev)
  gem 'graphiql-rails', '1.10.5'  # GraphQL IDE at /graphiql
  gem 'letter_opener', '1.10.0'   # Preview emails in browser
  gem 'listen', '3.10.1'          # File-watching for Lookbook live reload
  gem 'rack-mini-profiler', '5.0.2' # In-page performance profiler (?pp=help in dev)
  gem 'rails-erd', '2.2.0'        # Entity-relationship diagrams
  gem 'rdoc', '8.2.0'             # Documentation generator
  gem 'rubocop', '1.93.0', require: false
  gem 'rubocop-graphql', '1.9.0', require: false
  gem 'rubocop-performance', '1.27.0', require: false
  gem 'rubocop-rails', '2.38.0', require: false
  gem 'rubocop-rake', '0.7.1', require: false
  gem 'rubocop-rspec', '3.11.0', require: false
  gem 'ruby-lsp', '0.26.11', require: false # Ruby language server (IDE support)
  gem 'ruby-lsp-rails', '0.4.8', require: false # Rails-aware completions
  gem 'spring', '4.7.0'           # Application preloader
  gem 'web-console', '4.3.0'      # In-browser Rails console
  gem 'yard', '0.9.47'            # API documentation
end

group :test do
  gem 'axe-core-rspec', '4.14.0'  # Accessibility testing
  gem 'capybara', '3.40.0'        # Browser simulation
  gem 'capybara-playwright-driver', '0.5.16', require: false # Every browser test, and visual regression screenshots
  gem 'cucumber-rails', '4.2.0', require: false # BDD acceptance tests
  gem 'database_cleaner-active_record', '2.2.2' # Clean DB between tests
  gem 'factory_bot_rails', '6.5.1' # Test data factories
  gem 'faker', '3.8.0'            # Fake data generation
  gem 'graphql-client', '0.26.0'  # GraphQL API test client
  gem 'json-schema', '6.2.1'      # JSON Schema validation for structured data tests
  gem 'playwright-ruby-client', '1.65.1', require: false # Keep in step with the playwright npm package
  gem 'pundit-matchers', '4.0.0'  # Policy spec matchers
  gem 'rspec-rails', '8.1.0'      # Test framework
  gem 'shoulda-matchers', '8.0.1' # Model/controller matchers
  gem 'simplecov', '1.4.0', require: false # Code coverage
  gem 'test-prof', '1.7.1'        # Test suite profiling (factory profiler, FactoryDefault)
  gem 'timecop', '0.9.12'         # Time travel in tests
  gem 'vcr', '6.4.1'              # Record/replay HTTP interactions
  gem 'webmock', '4.4.1'          # Stub HTTP requests (used by VCR)
end
