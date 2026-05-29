# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::MockCatalog do
  describe ".categories" do
    it "returns the supported categories" do
      expect(described_class.categories).to eq(%w[tech finance markets])
    end
  end

  describe ".valid_category?" do
    it "accepts known categories" do
      expect(described_class.valid_category?("tech")).to be(true)
    end

    it "rejects unknown categories" do
      expect(described_class.valid_category?("sports")).to be(false)
    end
  end

  describe ".articles_for" do
    it "returns 30 articles for a valid category" do
      articles = described_class.articles_for("tech")

      expect(articles.size).to eq(30)
    end

    it "includes the required article fields" do
      article = described_class.articles_for("finance").first

      expect(article.keys).to contain_exactly(:id, :title, :summary, :publishedAt, :source)
    end

    it "raises for invalid categories" do
      expect { described_class.articles_for("invalid") }.to raise_error(ArgumentError, /Invalid category/)
    end
  end
end
