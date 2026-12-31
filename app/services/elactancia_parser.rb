# frozen_string_literal: true

class ElactanciaParser
  RISK_LEVELS = {
    0 => {
      label: "Compatible",
      color: "#73ae42",
      english: "Safe — compatible with breastfeeding (best option)"
    },
    1 => {
      label: "Compatibilidad probable",
      color: "#db9e27",
      english: "Probably safe — likely compatible with breastfeeding"
    },
    2 => {
      label: "Compatibilidad limitada",
      color: "#d07327",
      english: "Limited compatibility — use with caution while breastfeeding"
    },
    3 => {
      label: "Incompatible",
      color: "#b94a48",
      english: "Incompatible — avoid while breastfeeding"
    }
  }.freeze

  # Parse a product detail HTML page into a structured hash.
  # @param html [String] Raw HTML from /buscar/ endpoint
  # @return [Hash] Parsed product data
  def self.parse(html)
    doc = Nokogiri::HTML(html)

    {
      name: extract_name(doc),
      safety: extract_safety(doc),
      description: extract_description(doc),
      drug_class: extract_drug_class(doc),
      pharmacokinetics: extract_pharmacokinetics(doc),
      alternatives: extract_alternatives(doc),
      source_url: nil
    }
  end

  private

  def self.extract_name(doc)
    doc.at_css("h1")&.text&.strip
  end

  def self.extract_safety(doc)
    # The risk level is encoded as CSS class "risk-level{N}" on key elements.
    # Example: <div class="box grey-box squared risk-level2">
    # Also present on h1 as "risk-level2-prods" (with suffix) — we match the div first.
    level = nil

    # Find a div with class like "risk-level0", "risk-level1", etc. (not "risk-level0-legend")
    doc.css("div").each do |el|
      classes = el["class"].to_s.split
      match = classes.find { |c| c.match?(/\Arisk-level\d\z/) }
      if match
        level = match.match(/risk-level(\d)/)[1].to_i
        break
      end
    end

    # Fallback: check the h1 class (has "risk-level2-prods" style suffix)
    if level.nil?
      h1 = doc.at_css("h1")
      h1_class = h1&.[]("class").to_s
      m = h1_class.match(/risk-level(\d)/)
      level = m[1].to_i if m
    end

    return unknown_risk if level.nil?

    risk_info = RISK_LEVELS[level] || unknown_risk
    {
      level: level,
      label: risk_info[:label],
      color: risk_info[:color],
      english: risk_info[:english]
    }
  end

  def self.extract_description(doc)
    # The risk comment div contains the full product description
    comment_div = doc.at_css("[class*='risk-comment-level']")
    if comment_div
      text = comment_div.text.strip
      return text unless text.empty?
    end

    # Fallback: paragraphs near the risk box
    paragraphs = doc.css("div.col-xs-12 p, div.product-description p, .description p")
    return nil if paragraphs.empty?

    paragraphs.map { |p| p.text.strip }.reject(&:empty?).first(3).join(" ")
  end

  def self.extract_drug_class(doc)
    # Look for drug class/group label
    label = doc.css("td, th, dt, dd").find { |el| el.text.strip.match?(/grupo|clase|class|group/i) }
    label&.next_element&.text&.strip
  end

  def self.extract_pharmacokinetics(doc)
    data = {}

    # Find all tables on the page and look for pharmacokinetic data
    doc.css("table").each do |table|
      table.css("tr").each do |row|
        # Skip header rows (all <th>)
        next if row.css("td").empty?

        cells = row.css("td").map { |c| c.text.strip }
        next if cells.length < 2

        key = cells[0].gsub(/\s+/, " ").strip
        value = cells[1].strip
        next if key.empty? || value.empty?

        data[key] = value
      end
    end

    # Also check definition lists
    doc.css("dl").each do |dl|
      keys = dl.css("dt").map { |dt| dt.text.strip }
      values = dl.css("dd").map { |dd| dd.text.strip }
      keys.zip(values).each do |k, v|
        data[k] = v if k && v && !k.empty? && !v.empty?
      end
    end

    data
  end

  def self.extract_alternatives(doc)
    alternatives = []

    # Look for sections labeled "alternatives" or "alternativas"
    doc.css("h2, h3, h4").each do |heading|
      next unless heading.text.strip.match?(/alternativ/i)

      # Collect list items following this heading
      sibling = heading.next_sibling
      while sibling
        if sibling.is_a?(Nokogiri::XML::Element)
          if sibling.name.match?(/^h[1-6]$/)
            break
          elsif sibling.name == "ul" || sibling.name == "ol"
            sibling.css("li").each { |li| alternatives << li.text.strip }
          elsif sibling.name == "p"
            text = sibling.text.strip
            alternatives << text unless text.empty?
          end
        end
        sibling = sibling.next_sibling
      end
    end

    alternatives.reject(&:empty?).uniq
  end

  def self.unknown_risk
    { level: nil, label: "Unknown", color: "#999999", english: "Compatibility information not available" }
  end
end
