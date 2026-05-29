# frozen_string_literal: true

module Feed
  # Orchestrates cache lookup, catalog fallback, and pagination for one feed request.
  #
  # +Builder+ is the main service object invoked by +Api::V1::FeedController+.
  # It wires together +Feed::Cache+ (Redis) and +Feed::Paginator+ (in-memory slice)
  # so the controller stays thin and only deals with HTTP concerns.
  #
  # == Request flow
  #
  # 1. +cache.fetch(category)+ — return cached articles or build via +MockCatalog+
  # 2. +Paginator#paginate+   — apply +page+ and +limit+ to the full list
  # 3. Return Hash ready for +render json:+
  #
  # == Example
  #
  #   Feed::Builder.new.call(category: "tech", page: 1, limit: 10)
  #
  # @see Api::V1::FeedController
  # @see Feed::Cache
  # @see Feed::Paginator
  # @see Articles::MockCatalog
  class Builder
    def initialize(cache: Cache.new)
      @cache = cache
    end

    def call(category:, page:, limit:)
      articles = @cache.fetch(category) do
        Articles::MockCatalog.articles_for(category)
      end

      Paginator.new(page: page, limit: limit).paginate(articles)
    end
  end
end
