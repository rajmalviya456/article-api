# frozen_string_literal: true

require "rails_helper"

RSpec.describe Feed::Cache do
  subject(:cache) { described_class.new }

  let(:category) { "tech" }
  let(:payload) { [{ id: 1, title: "Cached" }] }

  describe "#fetch" do
    it "stores and returns cached payloads per category" do
      first = cache.fetch(category) { payload }
      second = cache.fetch(category) { raise "should not rebuild" }

      expect(first).to eq(payload)
      expect(second).to eq(payload)
    end

    it "sets a five minute TTL" do
      cache.fetch(category) { payload }

      ttl = RedisConnection.client.ttl("feed:v1:#{category}")
      expect(ttl).to be_between(290, 300)
    end

    it "uses separate keys per category" do
      cache.fetch("tech") { [{ id: 1 }] }
      finance = cache.fetch("finance") { [{ id: 2 }] }

      expect(finance).to eq([{ id: 2 }])
    end
  end

  describe "#clear" do
    it "removes the cached payload" do
      cache.fetch(category) { payload }
      cache.clear(category)

      rebuilt = cache.fetch(category) { [{ id: 99 }] }
      expect(rebuilt).to eq([{ id: 99 }])
    end
  end
end
