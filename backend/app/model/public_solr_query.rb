require 'strscan'

# Maps field names in a public Lucene query to fields public searches may use; other "word:" stays text
class PublicSolrQuery
  ESCAPE = /\\u\h{4}|\\./m
  PHRASE = /"(?:\\.|[^"\\])*"/m
  RANGE = /[\[{](?:\\.|#{PHRASE}|[^\]}"\\])*[\]}]/m
  TERM_CHAR = %r{[^[:space:]!():^\[\]"{}~/\\]}
  TERM = /(?:#{ESCAPE}|(?![+-])#{TERM_CHAR})(?:#{ESCAPE}|#{TERM_CHAR})*/m
  FIELD_SEPARATOR = /[[:space:]]*:/

  def self.rewrite(query)
    query = query.to_s
    invalid if query.include?('{!')

    scanner = StringScanner.new(query)
    out = +''
    ranges = true
    until scanner.eos?
      if (quoted = scanner.scan(PHRASE) || (ranges && scanner.scan(RANGE)))
        out << quoted
      elsif (term = scanner.scan(TERM))
        out << (scanner.check(FIELD_SEPARATOR) ? field_or_text(term, scanner) : term)
      else
        ranges = false if scanner.check(/[\[{]/)
        out << scanner.getch
      end
    end
    out
  end

  def self.field_or_text(term, scanner)
    name = unescape(term)
    return public_field(name) if name == '*' || name.match?(AdvancedQueryString::SOLR_FIELD_NAME)

    term + scanner.scan(FIELD_SEPARATOR).sub(':', '\\:')
  end

  def self.public_field(name)
    return name if name == '*'

    field = AdvancedQueryString::PUBLIC_FIELDS.fetch(name, name)
    Search.public_field?(field) ? field : invalid
  end

  def self.unescape(term)
    term.gsub(ESCAPE) { |escape| escape.length == 6 ? unicode(escape[2..]) : escape[1] }
  end

  def self.unicode(hex)
    hex.hex.chr(Encoding::UTF_8)
  rescue RangeError
    "\uFFFD"
  end

  def self.invalid
    raise BadParamsException.new(:q => ["Invalid query"])
  end

  private_class_method :field_or_text, :public_field, :unescape, :unicode, :invalid
end
