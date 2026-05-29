# frozen_string_literal: true

# Per-IP request rate limiter backed by Redis counters (no third-party gem).
#
# Enforces a configurable number of requests per fixed time window for each
# client IP. Invoked from +ApplicationController#enforce_rate_limit!+ when a
# child controller registers limits via +rate_limit+.
#
# == Algorithm
#
# 1. Derive a bucket: +Time.current.to_i / window_seconds+
# 2. Redis key: +rate_limit:<namespace>:<ip>:<bucket>+
# 3. +INCR+ the key; on first increment, +EXPIRE window_seconds+
# 4. Allow while count <= limit; otherwise raise +RateLimitExceeded+
#
# == HTTP integration
#
# When +check!+ raises, the controller sets:
#
# * Status +429 Too Many Requests+
# * Header +Retry-After+ from +retry_after_seconds+ (seconds until window rolls)
#
# == Example
#
#   limiter = RateLimiter.new(limit: 30, window_seconds: 60)
#   limiter.check!("203.0.113.1")
#
# @see ApplicationController
# @see RedisConnection
class RateLimiter
  DEFAULT_LIMIT = 30
  DEFAULT_WINDOW_SECONDS = 60
  KEY_PREFIX = "rate_limit"

  RateLimitExceeded = Class.new(StandardError)

  def initialize(redis: RedisConnection.client, limit: DEFAULT_LIMIT, window_seconds: DEFAULT_WINDOW_SECONDS,
                 namespace: "default")
    @redis = redis
    @limit = limit
    @window_seconds = window_seconds
    @namespace = namespace
  end

  def check!(ip_address)
    return if allowed?(ip_address)

    raise RateLimitExceeded
  end

  def allowed?(ip_address)
    current_count(ip_address) <= @limit
  end

  def retry_after_seconds
    @window_seconds - (Time.current.to_i % @window_seconds)
  end

  def reset!(ip_address)
    @redis.del(bucket_key(ip_address))
  end

  private

  def current_count(ip_address)
    key = bucket_key(ip_address)
    count = @redis.incr(key)
    @redis.expire(key, @window_seconds) if count == 1
    count
  end

  def bucket_key(ip_address)
    bucket = Time.current.to_i / @window_seconds
    "#{KEY_PREFIX}:#{@namespace}:#{ip_address}:#{bucket}"
  end
end
