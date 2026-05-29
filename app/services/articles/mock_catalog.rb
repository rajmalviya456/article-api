# frozen_string_literal: true

# Namespace for article-related domain logic.
#
# Groups services that produce or represent article data. In this API, articles
# are mocked in memory rather than loaded from a database or external news API.
module Articles
  # In-memory generator of mock articles grouped by editorial category.
  #
  # +MockCatalog+ simulates a upstream content provider. When the feed cache
  # misses, this class builds a fixed-size list of articles for the requested
  # category. No network calls or ActiveRecord models are involved.
  #
  # == Supported categories
  #
  # * +tech+     — technology news
  # * +finance+  — personal/corporate finance
  # * +markets+  — stock and market coverage
  #
  # == Article shape
  #
  # Each article is a Hash with camelCase keys to match the JSON API contract:
  #
  #   { id:, title:, summary:, publishedAt:, source: }
  #
  # * +id+ — deterministic integer derived from category and sequence
  # * +publishedAt+ — ISO 8601 timestamp (newer articles have lower sequence numbers)
  # * +source+ — pseudo-random outlet name from a category-specific list
  #
  # == Example
  #
  #   Articles::MockCatalog.articles_for("tech")   # => Array of 30 hashes
  #   Articles::MockCatalog.valid_category?("tech") # => true
  #
  # @see Feed::Builder
  # @see Feed::Cache
  class MockCatalog
    CATEGORIES = %w[tech finance markets].freeze
    ARTICLES_PER_CATEGORY = 30

    SOURCES = {
      "tech" => %w[TechCrunch The\ Verge Ars\ Technica Wired],
      "finance" => %w[Bloomberg Reuters Financial\ Times CNBC],
      "markets" => %w[MarketWatch Barron's Investing.com Seeking\ Alpha]
    }.freeze

    class << self
      def categories
        CATEGORIES
      end

      def valid_category?(category)
        CATEGORIES.include?(category)
      end

      def articles_for(category)
        raise ArgumentError, "Invalid category: #{category}" unless valid_category?(category)

        ARTICLES_PER_CATEGORY.times.map do |index|
          build_article(category, index + 1)
        end
      end

      private

      def build_article(category, sequence)
        published_at = Time.zone.now - (sequence * 3).hours

        {
          id: id_for(category, sequence),
          title: "#{category.capitalize} headline #{sequence}",
          summary: "Summary for #{category} article #{sequence}. Mock content for the article feed API.",
          publishedAt: published_at.iso8601,
          source: SOURCES.fetch(category).sample(random: Random.new(id_for(category, sequence)))
        }
      end

      def id_for(category, sequence)
        category.bytes.sum * 1_000 + sequence
      end
    end
  end
end
