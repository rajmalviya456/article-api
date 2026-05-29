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
    it "stores rules on the controller class" do
      expect(controller.class.rate_limit_rules).to contain_exactly(
        hash_including(max_requests: 5, window_seconds: 60, only: [ :index ], except: [])
      )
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

    it "builds the limiter with the matching rule settings" do
      get :index

      expect(RateLimiter).to have_received(:new).with(
        hash_including(limit: 5, window_seconds: 60, namespace: "5:60:index:")
      )
    end
  end

  describe "multiple rate_limit declarations" do
    controller(described_class) do
      rate_limit max_requests: 30, window_seconds: 60, only: [ :index ]
      rate_limit max_requests: 5, window_seconds: 300, only: [ :create ]

      def index
        render json: { action: "index" }
      end

      def create
        render json: { action: "create" }
      end
    end

    let(:index_limiter) { instance_double(RateLimiter, check!: nil, retry_after_seconds: 10) }
    let(:create_limiter) { instance_double(RateLimiter, check!: nil, retry_after_seconds: 20) }

    before do
      routes.draw do
        get "index" => "anonymous#index"
        post "create" => "anonymous#create"
      end

      allow(RateLimiter).to receive(:new)
        .with(hash_including(limit: 30, window_seconds: 60))
        .and_return(index_limiter)
      allow(RateLimiter).to receive(:new)
        .with(hash_including(limit: 5, window_seconds: 300))
        .and_return(create_limiter)
    end

    it "applies the index rule to index" do
      get :index

      expect(index_limiter).to have_received(:check!)
      expect(create_limiter).not_to have_received(:check!)
    end

    it "applies the create rule to create" do
      post :create

      expect(create_limiter).to have_received(:check!)
      expect(index_limiter).not_to have_received(:check!)
    end
  end
end
