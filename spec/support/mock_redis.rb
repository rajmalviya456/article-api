# frozen_string_literal: true

require "mock_redis"

RSpec.configure do |config|
  config.before do
    RedisConnection.client = MockRedis.new
  end

  config.after do
    RedisConnection.reset!
  end
end
