# frozen_string_literal: true

module Feed
  # Slices an in-memory article array into a single page of results.
  #
  # +Paginator+ is a pure function object: it does not touch Redis or HTTP.
  # It normalizes +page+ and +limit+ from query parameters, computes offsets,
  # and returns both the article slice and pagination metadata for the JSON body.
  #
  # == Defaults and limits
  #
  # * +page+  — defaults to +1+ when missing, zero, or negative
  # * +limit+ — defaults to +10+ when missing or non-positive; capped at +50+
  #
  # == Response fragment
  #
  #   {
  #     articles: [...],   # slice for the current page
  #     meta: {
  #       page: 1,
  #       limit: 10,
  #       total: 30,         # total articles in the full list
  #       totalPages: 3      # ceil(total / limit)
  #     }
  #   }
  #
  # == Example
  #
  #   Feed::Paginator.new(page: 2, limit: 10).paginate(all_articles)
  #
  # @see Feed::Builder
  class Paginator
    DEFAULT_PAGE = 1
    DEFAULT_LIMIT = 10
    MAX_LIMIT = 50

    def initialize(page:, limit:)
      @page = normalize_page(page)
      @limit = normalize_limit(limit)
    end

    def paginate(articles)
      total = articles.size
      offset = (@page - 1) * @limit

      {
        articles: articles.slice(offset, @limit) || [],
        meta: {
          page: @page,
          limit: @limit,
          total: total,
          totalPages: total.zero? ? 0 : (total.to_f / @limit).ceil
        }
      }
    end

    attr_reader :page, :limit

    private

    def normalize_page(page)
      value = page.to_i
      value.positive? ? value : DEFAULT_PAGE
    end

    def normalize_limit(limit)
      value = limit.to_i
      value = DEFAULT_LIMIT unless value.positive?
      [ value, MAX_LIMIT ].min
    end
  end
end
