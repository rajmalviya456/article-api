# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V1::Feed", type: :request do
  let(:env) { { "REMOTE_ADDR" => "198.51.100.25" } }

  before do
    allow_any_instance_of(Api::V1::FeedController).to receive(:enforce_rate_limit!)
  end

  describe "GET /api/v1/feed" do
    it "returns paginated articles for a valid category" do
      get "/api/v1/feed", params: { category: "tech", page: 1, limit: 10 }, env: env

      expect(response).to have_http_status(:ok)

      body = JSON.parse(response.body, symbolize_names: true)
      expect(body[:articles].size).to eq(10)
      expect(body[:articles].first.keys).to contain_exactly(:id, :title, :summary, :publishedAt, :source)
      expect(body[:meta]).to eq(page: 1, limit: 10, total: 30, totalPages: 3)
    end

    Articles::MockCatalog.categories.each do |category|
      it "supports the #{category} category" do
        get "/api/v1/feed", params: { category: category }, env: env

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)["articles"]).not_to be_empty
      end
    end

    it "returns 400 when category is missing" do
      get "/api/v1/feed", env: env

      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)["error"]).to include("Invalid or missing category")
    end

    it "returns 400 for an unsupported category" do
      get "/api/v1/feed", params: { category: "sports" }, env: env

      expect(response).to have_http_status(:bad_request)
    end

    it "serves cached responses per category" do
      get "/api/v1/feed", params: { category: "finance", page: 1, limit: 5 }, env: env
      first_ids = JSON.parse(response.body)["articles"].map { |article| article["id"] }

      allow(Articles::MockCatalog).to receive(:articles_for).and_raise("cache miss should not hit catalog")

      get "/api/v1/feed", params: { category: "finance", page: 2, limit: 5 }, env: env
      second_ids = JSON.parse(response.body)["articles"].map { |article| article["id"] }

      expect(response).to have_http_status(:ok)
      expect(second_ids).not_to eq(first_ids)
    end
  end

  describe "rate limiting", :rate_limit do
    before do
      allow_any_instance_of(Api::V1::FeedController).to receive(:enforce_rate_limit!).and_call_original
    end

    it "returns 429 with Retry-After when the limit is exceeded" do
      30.times do
        get "/api/v1/feed", params: { category: "tech" }, env: env
        expect(response).to have_http_status(:ok)
      end

      get "/api/v1/feed", params: { category: "tech" }, env: env

      expect(response).to have_http_status(:too_many_requests)
      expect(response.headers["Retry-After"]).to be_present
      expect(JSON.parse(response.body)["error"]).to include("Rate limit exceeded")
    end

    it "tracks limits per IP address" do
      other_env = { "REMOTE_ADDR" => "198.51.100.99" }

      30.times { get "/api/v1/feed", params: { category: "tech" }, env: env }

      get "/api/v1/feed", params: { category: "tech" }, env: other_env

      expect(response).to have_http_status(:ok)
    end
  end
end
