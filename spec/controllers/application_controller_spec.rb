# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationController, type: :controller do
  controller(described_class) do
    rate_limit max_requests: 5, window_seconds: 60, only: [ :index ]

    def index
      render json: { ok: true }
    end

    def show
      render json: { ok: true }
    end
  end

  let(:limiter) { instance_double(RateLimiter, check!: nil, retry_after_seconds: 42) }

  before do
    routes.draw do
      get "index" => "anonymous#index"
      get "show" => "anonymous#show"
    end
    allow(RateLimiter).to receive(:new).and_return(limiter)
  end

  describe ".rate_limit" do
    it "stores max_requests and window_seconds on the controller class" do
      expect(controller.class.rate_limit_max_requests).to eq(5)
      expect(controller.class.rate_limit_window_seconds).to eq(60)
    end

    it "enforces rate limits only on listed actions" do
      get :index
      expect(limiter).to have_received(:check!).once

      show_limiter = instance_double(RateLimiter, check!: nil, retry_after_seconds: 42)
      allow(RateLimiter).to receive(:new).and_return(show_limiter)

      get :show

      expect(show_limiter).not_to have_received(:check!)
    end

    it "returns 429 with Retry-After when the limiter raises" do
      allow(limiter).to receive(:check!).and_raise(RateLimiter::RateLimitExceeded)

      get :index

      expect(response).to have_http_status(:too_many_requests)
      expect(response.headers["Retry-After"]).to eq("42")
    end

    it "builds the limiter with controller-specific settings" do
      get :index

      expect(RateLimiter).to have_received(:new).with(limit: 5, window_seconds: 60)
    end
  end
end
