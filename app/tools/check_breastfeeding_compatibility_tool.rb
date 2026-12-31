# frozen_string_literal: true

class CheckBreastfeedingCompatibilityTool < FastMcp::Tool
  tool_name "check_breastfeeding_compatibility"
  description "One-shot tool: search for a product and return its full breastfeeding compatibility information. " \
              "Automatically picks the best match (prefers generic ingredients over brand names). " \
              "Use this for questions like 'Is ibuprofen safe while breastfeeding?'"

  arguments do
    required(:product_name).filled(:string).description(
      "Name of the medication, food, substance, or product to check " \
      "(e.g. 'ibuprofen', 'alcohol', 'caffeine', 'amoxicillin', 'metformin'). " \
      "Spanish and English names both work."
    )
  end

  # Type priority: prefer active ingredient (producto) over synonyms and brand names
  TYPE_PRIORITY = %w[producto escritura sinonimo grupo marca].freeze

  def call(product_name:)
    results = ElactanciaClient.search(product_name.strip)

    if results.empty?
      return "No results found for '#{product_name}' in e-lactancia.org. " \
             "Try searching with the Spanish name or the generic (non-brand) name."
    end

    # Pick best match: prefer type priority, then exact/prefix name match
    normalized_query = product_name.strip.downcase
    best = results.min_by do |r|
      name = (r["nombre"] || r["nombre_es"] || r["nombre_paises"] || "").downcase
      type_score = TYPE_PRIORITY.index(r["term"]) || TYPE_PRIORITY.length
      # Exact match wins, then prefix match, then other
      name_score = if name == normalized_query then 0
                   elsif name.start_with?(normalized_query) then 1
                   else 2
                   end
      [type_score, name_score]
    end

    term_id = best["id"]
    term_type = best["term"]
    matched_name = best["nombre"] || best["nombre_es"] || best["nombre_paises"] || product_name

    html = ElactanciaClient.fetch_detail(term_id, term_type)

    if html.nil?
      return "Found '#{matched_name}' in the database but could not retrieve its details. " \
             "Try visiting: https://www.e-lactancia.org/buscar/?term_id=#{term_id}&term_type=#{term_type}"
    end

    info = ElactanciaParser.parse(html)
    source_url = "https://www.e-lactancia.org/buscar/?term_id=#{term_id}&term_type=#{term_type}"

    # If the search term differed from the matched name, note it
    header = if matched_name.downcase != product_name.downcase
               "Showing results for **#{matched_name}** (best match for '#{product_name}').\n\n"
             else
               ""
             end

    "#{header}#{format_product(info, source_url)}"
  end

  private

  def format_product(info, source_url)
    safety = info[:safety]
    lines = []

    lines << "# #{info[:name] || 'Product Information'}"
    lines << ""

    if safety[:level]
      lines << "## Breastfeeding Compatibility"
      lines << "**#{safety[:english]}**"
      lines << "Risk level: #{safety[:level]}/3 | Label: #{safety[:label]}"
      lines << ""
    end

    if info[:drug_class].present?
      lines << "**Drug class:** #{info[:drug_class]}"
      lines << ""
    end

    if info[:description].present?
      lines << "## Description"
      lines << info[:description]
      lines << ""
    end

    unless info[:pharmacokinetics].empty?
      lines << "## Pharmacokinetic Data"
      info[:pharmacokinetics].each { |k, v| lines << "- **#{k}:** #{v}" }
      lines << ""
    end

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
