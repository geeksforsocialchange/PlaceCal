# frozen_string_literal: true

module Types
  ID = GraphQL::Types::ID
  TAG_LIST_LIMIT = 1000

  module PartnerQueries
    def self.included(klass)
      klass.field :partner, PartnerType do
        description 'Retrieve one Partner based on specific ID'
        argument :id, ID, description: 'The ID of the partner'
      end

      klass.field :partner_connection, Types::PartnerType.connection_type do
        description \
          'Get partners in chunks'
      end

      klass.field :partners_by_tag, [PartnerType] do
        description 'Retrieve list of partners that have been given a certain tag. ' \
                    "Returns at most #{TAG_LIST_LIMIT} partners, ordered by name"
        argument :tag_id, ID, description: 'The ID of the tag'
      end
    end

    def partner(id:)
      Partner.visible.find(id)
    end

    def partner_connection(**_args)
      Partner.visible.all
    end

    def partners_by_tag(tag_id:)
      Partner.visible.joins(:tags).where(tags: { id: tag_id }).order(:name).limit(TAG_LIST_LIMIT)
    end
  end

  module ArticleQueries
    def self.included(klass)
      # klass.field :all_articles, [ArticleType] do
      #  description 'Return news articles from all sites for all partners'
      # end

      klass.field :article_connection, Types::ArticleType.connection_type do
        description \
          'Get articles in chunks'
      end

      klass.field :articles_by_tag, [Types::ArticleType] do
        description 'Find all news articles that have a given tag attached. ' \
                    "Returns at most #{TAG_LIST_LIMIT} articles, ordered by title"
        argument :tag_id, ID, description: 'The ID of the tag'
      end

      klass.field :articles_by_partner_tag, [Types::ArticleType] do
        description 'Find news articles were written by partner that had a given tag. ' \
                    "Returns at most #{TAG_LIST_LIMIT} articles, ordered by title"
        argument :tag_id, ID, description: 'The ID of the tag on the authoring partner'
      end
    end

    def article_connection(**_args)
      Article.global_newsfeed
    end

    def articles_by_tag(tag_id:)
      Article.with_tags(tag_id).global_newsfeed.order(:title).limit(TAG_LIST_LIMIT)
    end

    def articles_by_partner_tag(tag_id:)
      Article.with_partner_tag(tag_id).global_newsfeed.order(:title).limit(TAG_LIST_LIMIT)
    end
  end

  module SiteQueries
    def self.included(klass)
      klass.field :site, SiteType do
        description 'Retrieve one Site based on specific ID'
        argument :id, ID, description: 'The ID of the site'
      end

      klass.field :site_connection, Types::SiteType.connection_type do
        description \
          'Get sites in chunks'
      end
    end

    def site(id:)
      Site.find(id)
    end

    def site_connection(**_args)
      Site.all
    end
  end

  module MiscQueries
    def self.included(klass)
      klass.field :ping, String,
                  null: false,
                  description: 'Ping server, returns a happy message and a timestamp'
    end

    def ping
      "Hello World! The time is #{Time.current}"
    end
  end

  class QueryType < Types::BaseObject
    description "The base query schema for all of PlaceCal's GraphQL queries"

    # Add `node(id: ID!) and `nodes(ids: [ID!]!)`
    # include GraphQL::Types::Relay::HasNodeField
    # include GraphQL::Types::Relay::HasNodesField

    # Add root-level fields here.
    # They will be entry points for queries on your schema.

    include PartnerQueries
    include EventQueries
    include SiteQueries
    include ArticleQueries
    include MiscQueries
  end
end
