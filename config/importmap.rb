# frozen_string_literal: true

# Pin npm packages by running ./bin/importmap
# Both admin and public interfaces use importmap-rails

# Single application entrypoint for both admin and public
pin 'application'

# Hotwired packages
# stimulus and stimulus-loading are provided by stimulus-rails gem assets
pin '@hotwired/stimulus', to: 'stimulus.min.js'
pin '@hotwired/stimulus-loading', to: 'stimulus-loading.js'
# turbo-rails from CDN (gem asset has compatibility issues with importmap)
pin '@hotwired/turbo-rails', to: 'https://cdn.jsdelivr.net/npm/@hotwired/turbo-rails@8.0.23/+esm'
pin '@hotwired/turbo', to: 'https://cdn.jsdelivr.net/npm/@hotwired/turbo@8.0.23/+esm'

# External dependencies
# jsdelivr bundles ESM with sub-dependencies inline (more reliable than esm.sh).
# Maps must use jsdelivr, not esm.sh: esm.sh serves a different build per browser
# via User-Agent sniffing, and Safari's transitive maplibre-gl fetch hangs forever,
# so the map's dynamic import() rejects and nothing renders (works fine in Chrome).
pin 'tom-select', to: 'https://cdn.jsdelivr.net/npm/tom-select@2.7.0/+esm', preload: false
pin 'dompurify', to: 'https://cdn.jsdelivr.net/npm/dompurify@3.5.2/+esm', preload: false
pin 'leaflet', to: 'https://cdn.jsdelivr.net/npm/leaflet@1.9.4/+esm', preload: false

# MapLibre GL for vector tile rendering with custom styles
pin 'maplibre-gl', to: 'https://cdn.jsdelivr.net/npm/maplibre-gl@6.23.1/+esm', preload: false
# maplibre-gl-leaflet 0.1.x is the first line to declare maplibre-gl v6 peer compat.
# Its plain module, not +esm: jsDelivr's +esm bundle hard-codes its own maplibre-gl version instead of using the pin above.
pin '@maplibre/maplibre-gl-leaflet', to: 'https://cdn.jsdelivr.net/npm/@maplibre/maplibre-gl-leaflet@0.1.4/dist/leaflet-maplibre-gl.mjs', preload: false

# Marker clustering for directory overview map
pin 'leaflet.markercluster', to: 'https://cdn.jsdelivr.net/npm/leaflet.markercluster@2.0.0/+esm', preload: false

# Stimulus controllers - pinned from app/javascript/controllers
# preload: false ensures lazy-loaded controllers are only fetched when needed
pin_all_from 'app/javascript/controllers', under: 'controllers', preload: false

# Controller mixins - shared utilities for controllers
pin_all_from 'app/javascript/controllers/mixins', under: 'controllers/mixins', preload: false
