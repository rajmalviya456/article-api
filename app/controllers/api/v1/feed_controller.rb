# frozen_string_literal: true

# Versioned public HTTP API surface.
#
# All externally consumed JSON endpoints live under +/api/v1/+ so future
# breaking changes can ship as +/api/v2/+ without disturbing existing clients.
module Api
  # First stable version of the Article API.
  module V1
    # Serves paginated, cached mock articles for a editorial category.
    #
    # == Route
    #
    #   GET /api/v1/feed
    #
    # == Query parameters
    #
    # [category] *required* — +tech+, +finance+, or +markets+
    # [page]     optional — page number (default: 1)
    # [limit]    optional — page size (default: 10, max: 50)
    #
    # == Success response (200)
    #
    #   { "articles": [...], "meta": { "page", "limit", "total", "totalPages" } }
    #
    # Each article includes: +id+, +title+, +summary+, +publishedAt+, +source+
    #
    # == Error responses
    #
    # * +400 Bad Request+ — missing or invalid +category+
    # * +429 Too Many Requests+ — rate limit exceeded (via +ApplicationController.rate_limit+)
    #
    # == Rate limiting
    #
    #   rate_limit max_requests: 30, window_seconds: 60, only: [:index]
    #
    # == Responsibilities
    #
    # This controller validates the category parameter and delegates feed assembly
    # to +Feed::Builder+. It does not talk to Redis directly; caching and rate
    # limiting are configured on the base controller and enforced via +RateLimiter+.
    #
    # @see Feed::Builder
    # @see ApplicationController
    # @see Articles::MockCatalog
    class FeedController < ApplicationController
      rate_limit max_requests: 30, window_seconds: 60, only: [ :index ]

      def index
        return render_invalid_category unless valid_category?

        render json: feed_payload, status: :ok
      end

      private

      def feed_payload
        Feed::Builder.new.call(
          category: category_param,
          page: params[:page],
          limit: params[:limit]
        )
      end

      def category_param
        params[:category].to_s
      end

      def valid_category?
        Articles::MockCatalog.valid_category?(category_param)
      end

      def render_invalid_category
        render json: {
          error: "Invalid or missing category. Allowed values: #{Articles::MockCatalog.categories.join(', ')}"
        }, status: :bad_request
      end
    end
  end
end
