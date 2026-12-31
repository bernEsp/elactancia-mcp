# frozen_string_literal: true

class GetProductInfoTool < FastMcp::Tool
  tool_name "get_product_info"
  description "Get detailed breastfeeding compatibility information for a specific product by its ID. " \
              "Returns safety level, pharmacokinetic data, description, and safer alternatives. " \
              "Use search_product first to find the term_id and term_type."

  arguments do
    required(:term_id).filled(:integer).description(
      "Numeric product ID obtained from search_product results (e.g. 816 for Ibuprofeno)"
    )
    required(:term_type).filled(:string).description(
      "Term type from search_product results. One of: 'producto', 'marca', 'sinonimo', 'escritura', 'grupo'"
    )
  end

  def call(term_id:, term_type:)
    html = ElactanciaClient.fetch_detail(term_id, term_type)

    if html.nil?
      return "Could not retrieve product information for ID #{term_id}. " \
             "Please verify the term_id and term_type are correct."
    end

    info = ElactanciaParser.parse(html)
    source_url = "https://www.e-lactancia.org/buscar/?term_id=#{term_id}&term_type=#{term_type}"

    format_product(info, source_url)
  end

  private

  def format_product(info, source_url)
    safety = info[:safety]
    lines = []

    lines << "# #{info[:name] || 'Product Information'}"
    lines << ""

    # Safety level — the most important info
    if safety[:level]
      lines << "## Breastfeeding Compatibility"
      lines << "**Level #{safety[:level]}/3** — #{safety[:english]}"
      lines << "Spanish label: #{safety[:label]} (#{safety[:color]})"
      lines << ""
    end

    # Drug class
    if info[:drug_class].present?
      lines << "**Drug class:** #{info[:drug_class]}"
      lines << ""
    end

    # Description
    if info[:description].present?
      lines << "## Description"
      lines << info[:description]
      lines << ""
    end

    # Pharmacokinetics
    unless info[:pharmacokinetics].empty?
      lines << "## Pharmacokinetic Data"
      info[:pharmacokinetics].each do |key, value|
        lines << "- **#{key}:** #{value}"
      end
      lines << ""
    end

    # Alternatives
    unless info[:alternatives].empty?
      lines << "## Safer Alternatives"
      info[:alternatives].each { |alt| lines << "- #{alt}" }
      lines << ""
    end

    lines << "---"
    lines << "Source: #{source_url}"
    lines << "*Data from e-lactancia.org (APILAM). Always consult a healthcare professional.*"

    lines.join("\n")
  end
end
