# frozen_string_literal: true

# The day-long caches that list partners and their events on the directory
class DirectoryCache
  KEYS = [
    *%w[partner_locations recent_partners upcoming_events partner_event_counts].map { "directory/#{it}" },
    *%w[partners events].map { "sitemap/directory/#{it}" },
    DirectoryStatsQuery::CACHE_KEY
  ].freeze

  def self.clear
    Rails.cache.delete_multi(KEYS)
  end
end
