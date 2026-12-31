# frozen_string_literal: true

class ElactanciaClient
  BASE_URL = "https://www.e-lactancia.org"
  HEADERS = {
    "User-Agent" => "elactancia-mcp/1.0 (https://github.com/elactancia-mcp)",
    "Accept" => "application/json, text/html"
  }.freeze

  # Search products by name. Returns up to 20 results.
  # @param query [String] Search term
  # @return [Array<Hash>] List of matches with id, nombre, term keys
  def self.search(query)
    response = HTTParty.get(
      "#{BASE_URL}/megasearch/",
      query: { query: query },
      headers: HEADERS,
      timeout: 10
    )

    return [] unless response.success?

    response.parsed_response || []
  rescue HTTParty::Error, Errno::ECONNREFUSED, Net::OpenTimeout, Net::ReadTimeout => e
    Rails.logger.error("ElactanciaClient.search error: #{e.message}")
    []
  end

  # Fetch the HTML detail page for a product.
  # @param term_id [Integer] Product ID from search results
  # @param term_type [String] Term type: producto, marca, sinonimo, etc.
  # @return [String, nil] Raw HTML body or nil on error
  def self.fetch_detail(term_id, term_type)
    response = HTTParty.get(
      "#{BASE_URL}/buscar/",
      query: { term_id: term_id, term_type: term_type },
      headers: HEADERS,
      timeout: 15,
      follow_redirects: true
    )

    return nil unless response.success?

    response.body
  rescue HTTParty::Error, Errno::ECONNREFUSED, Net::OpenTimeout, Net::ReadTimeout => e
    Rails.logger.error("ElactanciaClient.fetch_detail error: #{e.message}")
    nil
  end
end
