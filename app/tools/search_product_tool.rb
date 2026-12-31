# frozen_string_literal: true

class SearchProductTool < FastMcp::Tool
  tool_name "search_product"
  description "Search for a medication, substance, food, or product in the e-lactancia.org database. " \
              "Returns a list of matching results with their IDs and types. " \
              "Use this to find product IDs before calling get_product_info."

  arguments do
    required(:query).filled(:string).description(
      "Search term (e.g. 'ibuprofeno', 'alcohol', 'amoxicillin', 'caffeine'). " \
      "Supports Spanish and English names, brand names, and synonyms."
    )
  end

  def call(query:)
    results = ElactanciaClient.search(query.strip)

    if results.empty?
      return "No results found for '#{query}'. Try a different spelling or the Spanish name of the product."
    end

    lines = ["Found #{results.length} result(s) for '#{query}':\n"]

    results.each_with_index do |r, i|
      name = r["nombre"] || r["nombre_es"] || r["nombre_paises"] || "Unknown"
      type = r["term"]
      id = r["id"]

      type_label = case type
                   when "producto" then "Product (active ingredient)"
                   when "marca" then "Brand name"
                   when "sinonimo" then "Synonym/alternative name"
                   when "escritura" then "Alternative spelling"
                   when "grupo" then "Category group"
                   else type
                   end

      lines << "#{i + 1}. #{name} (ID: #{id}, Type: #{type_label})"
    end

    lines << "\nUse get_product_info(term_id, term_type) or check_breastfeeding_compatibility(product_name) for details."
    lines.join("\n")
  end
end
