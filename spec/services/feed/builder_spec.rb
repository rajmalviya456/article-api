# frozen_string_literal: true

require "rails_helper"

RSpec.describe Feed::Builder do
  subject(:builder) { described_class.new }

  describe "#call" do
    it "returns paginated mock articles" do
      result = builder.call(category: "markets", page: 1, limit: 5)

      expect(result[:articles].size).to eq(5)
      expect(result[:meta]).to include(page: 1, limit: 5, total: 30, totalPages: 6)
    end

    it "reuses cached category data across pages" do
      catalog_calls = 0
      allow(Articles::MockCatalog).to receive(:articles_for).with("tech") do
        catalog_calls += 1
        [{ id: 1 }, { id: 2 }]
      end

      service = described_class.new
      service.call(category: "tech", page: 1, limit: 1)
      service.call(category: "tech", page: 2, limit: 1)

      expect(catalog_calls).to eq(1)
    end
  end
end
