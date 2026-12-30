# frozen_string_literal: true

namespace :robots do
  desc 'Generate production robots.txt templates from the pinned ai.robots.txt list'
  task update: :environment do
    RobotsUpdater.call
  end
end
