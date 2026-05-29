# frozen_string_literal: true

require "redis"

# Shared Redis client accessor for the Article API application.
#
# This module is the single entry point for all Redis operations (feed caching and
# rate limiting). Centralizing the client avoids scattering +Redis.new+ calls
# across services and makes it easy to substitute a test double.
#
# == Configuration
#
# * +REDIS_URL+ environment variable (default: +redis://127.0.0.1:6379/0+)
# * Loaded at boot via +config/initializers/redis.rb+
#
# == Production usage
#
#   RedisConnection.client.get("feed:v1:tech")
#
# == Test usage
#
# Specs assign an in-memory client before each example:
#
#   RedisConnection.client = MockRedis.new
#   RedisConnection.reset!  # clears memoization between examples
#
# @see Feed::Cache
# @see RateLimiter
module RedisConnection
  class << self
    def client
      @client ||= build_client
    end

    def client=(redis_client)
      @client = redis_client
    end

    def reset!
      @client = nil
    end

    private

    def build_client
      Redis.new(url: ENV.fetch("REDIS_URL", "redis://127.0.0.1:6379/0"))
    end
  end
end
