# frozen_string_literal: true

module PlaceCal
  # Works out release labels for a PR from the rules in .github/release-drafter.yml.
  class PrLabels
    def initialize(config)
      @rules = config.fetch('autolabeler')
      @known = (@rules.map { |rule| rule['label'] } + config.fetch('categories').flat_map { |c| c['labels'] }).uniq
    end

    # Empty when the PR already has a release label, so labels set by hand stay as they are.
    def missing(title:, branch:, labels:)
      return [] if labels.intersect?(@known)

      @rules.select { |rule| match?(rule['title'], title) || match?(rule['branch'], branch) }
            .map { |rule| rule['label'] }
    end

    private

    def match?(patterns, text)
      Array(patterns).any? { |pattern| regexp(pattern).match?(text) }
    end

    def regexp(pattern)
      source, flags = pattern.match(%r{\A/(.*)/(i?)\z}).captures
      Regexp.new(source, flags == 'i')
    end
  end
end
