# frozen_string_literal: true

# Namespace for feed assembly: caching, pagination, and response building.
#
# Objects under +Feed+ cooperate to produce the JSON payload returned by
# +GET /api/v1/feed+. They sit between the controller and the mock catalog.
module Feed
  # Redis-backed cache for full category article lists.
  #
  # Caching happens *per category*, not per page. One Redis key stores the
  # complete array of mock articles for +tech+, +finance+, or +markets+.
  # Pagination is applied after reading from cache (see +Feed::Paginator+).
  #
  # This design keeps Redis key cardinality low (three keys in steady state)
  # while still supporting arbitrary +page+ and +limit+ query parameters.
  #
  # == Cache key format
  #
  #   feed:v1:<category>    # e.g. feed:v1:tech
  #
  # == TTL
  #
  # Five minutes (+TTL+). Implemented with +SETEX+ so keys expire automatically.
  #
  # == Usage
  #
  #   cache = Feed::Cache.new
  #   articles = cache.fetch("tech") { Articles::MockCatalog.articles_for("tech") }
  #
  # On a cache hit, the block is not executed. On a miss, the block runs,
  # the result is JSON-serialized into Redis, and the in-memory payload is returned.
  #
  # @see Feed::Builder
  # @see RedisConnection
  class Cache
    TTL = 5.minutes
    KEY_PREFIX = "feed:v1"

    def initialize(redis: RedisConnection.client)
      @redis = redis
    end

    def fetch(category, &block)
      key = cache_key(category)
      cached = @redis.get(key)

      return JSON.parse(cached, symbolize_names: true) if cached

      payload = block.call
      @redis.setex(key, TTL.to_i, payload.to_json)
      payload
    end

    def clear(category)
      @redis.del(cache_key(category))
    end

    private

    def cache_key(category)
      "#{KEY_PREFIX}:#{category}"
    end
  end
end
