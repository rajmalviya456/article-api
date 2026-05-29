# frozen_string_literal: true

require "rails_helper"

RSpec.describe Feed::Paginator do
  let(:articles) { (1..25).map { |id| { id: id } } }

  describe "#paginate" do
    it "returns the requested page slice" do
      result = described_class.new(page: 2, limit: 10).paginate(articles)

      expect(result[:articles].map { |a| a[:id] }).to eq((11..20).to_a)
    end

    it "includes pagination metadata" do
      result = described_class.new(page: 2, limit: 10).paginate(articles)

      expect(result[:meta]).to eq(page: 2, limit: 10, total: 25, totalPages: 3)
    end

    it "defaults invalid page and limit values" do
      result = described_class.new(page: 0, limit: -5).paginate(articles)

      expect(result[:meta][:page]).to eq(1)
      expect(result[:meta][:limit]).to eq(10)
      expect(result[:articles].size).to eq(10)
    end

    it "caps limit at 50" do
      result = described_class.new(page: 1, limit: 100).paginate(articles)

      expect(result[:meta][:limit]).to eq(50)
    end
  end
end
