# frozen_string_literal: true

require "rails_helper"

RSpec.describe RateLimiter do
  subject(:limiter) { described_class.new }

  let(:ip_address) { "203.0.113.10" }

  describe "#allowed?" do
    it "allows up to 30 requests per minute" do
      30.times { expect(limiter.allowed?(ip_address)).to be(true) }
      expect(limiter.allowed?(ip_address)).to be(false)
    end
  end

  describe "#check!" do
    it "raises when the limit is exceeded" do
      30.times { limiter.check!(ip_address) }

      expect { limiter.check!(ip_address) }.to raise_error(RateLimiter::RateLimitExceeded)
    end
  end

  describe "#retry_after_seconds" do
    it "returns seconds remaining in the current window" do
      travel_to Time.zone.parse("2025-05-29 12:00:45") do
        expect(limiter.retry_after_seconds).to eq(15)
      end
    end

    it "respects a custom window size" do
      custom = described_class.new(window_seconds: 120)

      travel_to Time.zone.parse("2025-05-29 12:00:30") do
        expect(custom.retry_after_seconds).to eq(90)
      end
    end
  end

  describe "custom limit and window" do
    subject(:limiter) { described_class.new(limit: 2, window_seconds: 60) }

    it "allows only the configured number of requests" do
      2.times { expect(limiter.allowed?(ip_address)).to be(true) }
      expect(limiter.allowed?(ip_address)).to be(false)
    end
  end

  describe "#reset!" do
    it "clears the counter for an IP" do
      30.times { limiter.allowed?(ip_address) }
      limiter.reset!(ip_address)

      expect(limiter.allowed?(ip_address)).to be(true)
    end
  end
end
