# frozen_string_literal: true

# Small Coron-to-EMEHCS (eme) transpiler.
class CoronToEme
  Token = Struct.new(:type, :text)

  Literal = Struct.new(:value)
  Name = Struct.new(:name)
  Unary = Struct.new(:op, :value)
  Binary = Struct.new(:op, :left, :right)
  Apply = Struct.new(:function, :arguments)
  Lambda = Struct.new(:parameters, :body)
  Binding = Struct.new(:name, :value)
  Let = Struct.new(:bindings, :body)
  Branch = Struct.new(:condition, :value)
  Case = Struct.new(:branches)

  OPERATORS = %w[== != <= >= && || + - * / % < > =].freeze

  def self.transpile(source)
    new(source).transpile
  end

  def initialize(source)
    @source = source
  end

  def transpile
    definitions = []
    expressions = []

    pending = +''
    @source.each_line do |raw_line|
      line = raw_line.sub(/--.*$/, '').strip
      next if line.empty?
      next if line.include?('::')

      line = line.sub(/\s*\|\s*$/, '')
      line = line.split(/\s+\|\s*/).first if line.include?('|')
      pending << ' ' unless pending.empty?
      pending << line
      next if !pending.empty? && paren_balance(pending).positive?

      line = pending.strip
      pending.clear

      equals = top_level_token(line, '=')
      if equals && !line[equals, 2]&.start_with?('==')
        name = line[0, equals].strip
        body = line[equals + 1..].strip
        definitions << [name, parse(body)] if valid_name?(name)
      else
        expressions << line unless line.empty?
      end
    end
    unless pending.empty?
      line = pending.strip
      equals = top_level_token(line, '=')
      if equals && !line[equals, 2]&.start_with?('==')
        name = line[0, equals].strip
        body = line[equals + 1..].strip
        definitions << [name, parse(body)] if valid_name?(name)
      else
        expressions << line unless line.empty?
      end
    end

    sections = definitions.map do |name, body|
      "#{emit(body)} -> >#{name}"
    end
    sections.concat(expressions.map { |expression| emit(parse(expression)) })
    sections.join("\n|\n")
  end

  private

  def paren_balance(source)
    source.count('(') - source.count(')')
  end

  def top_level_token(line, wanted)
    depth = 0
    i = 0
    while i < line.length
      case line[i]
      when '('
        depth += 1
      when ')'
        depth -= 1
      else
        if depth.zero? && line[i, wanted.length] == wanted
          next_index = i + wanted.length
          previous = i.positive? ? line[i - 1] : nil
          following = next_index < line.length ? line[next_index] : nil
          unless previous == '=' || following == '='
            return i
          end
        end
      end
      i += 1
    end
    nil
  end

  def valid_name?(name)
    /\A[A-Za-z_][A-Za-z0-9_]*\z/.match?(name)
  end

  def tokenize(source)
    tokens = []
    i = 0
    while i < source.length
      char = source[i]
      if char.match?(/\s/)
        i += 1
      elsif char == '"'
        i += 1
        value = +''
        while i < source.length && source[i] != '"'
          if source[i] == '\\' && i + 1 < source.length
            i += 1
          end
          value << source[i]
          i += 1
        end
        i += 1
        tokens << Token.new(:string, value)
      elsif char.match?(/[0-9]/)
        j = i
        j += 1 while j < source.length && source[j].match?(/[0-9]/)
        tokens << Token.new(:number, source[i...j])
        i = j
        next
      elsif char.match?(/[A-Za-z_]/)
        j = i
        j += 1 while j < source.length && source[j].match?(/[A-Za-z0-9_!?]/)
        tokens << Token.new(:name, source[i...j])
        i = j
        next
      elsif source[i, 2].then { |operator| OPERATORS.include?(operator) }
        tokens << Token.new(:operator, source[i, 2])
        i += 2
        next
      elsif OPERATORS.include?(char)
        tokens << Token.new(:operator, char)
        i += 1
      else
        type = case char
               when '(' then :lparen
               when ')' then :rparen
               when ',' then :comma
               when ':' then :colon
               when '[' then :lbracket
               when ']' then :rbracket
               else :other
               end
        tokens << Token.new(type, char)
        i += 1
      end
    end
    tokens
  end

  class Parser
    attr_reader :tokens

    def initialize(tokens)
      @tokens = tokens
      @index = 0
    end

    def parse
      expression = parse_expression
      expression
    end

    def parse_expression(min_precedence = 0)
      left = parse_atom
      left = parse_rest(left, min_precedence)
      left
    end

    private

    def parse_rest(left, min_precedence)
      while (operator = peek)
        break unless operator.type == :operator

        precedence = precedence_for(operator.text)
        break if precedence < min_precedence

        consume
        right = parse_expression(precedence + 1)
        left = CoronToEme::Binary.new(operator.text, left, right)
      end

      adjacent = []
      while atom_start?(peek)
        adjacent << parse_atom
      end
      unless adjacent.empty?
        if adjacent.last.is_a?(CoronToEme::Name) && !left.is_a?(CoronToEme::Name)
          left = CoronToEme::Apply.new(adjacent.last, [left, *adjacent[0...-1]])
        elsif adjacent.first.is_a?(CoronToEme::Name) && left.is_a?(CoronToEme::Name)
          left = CoronToEme::Apply.new(left, adjacent)
        else
          left = CoronToEme::Apply.new(left, adjacent)
        end
      end
      left
    end

    def precedence_for(operator)
      case operator
      when '||', 'or' then 10
      when '&&' then 20
      when '==', '!=', '<', '>', '<=', '>=' then 30
      when '+', '-' then 40
      when '*', '/', '%' then 50
      when '=' then 5
      else 40
      end
    end

    def parse_atom
      token = peek
      raise ArgumentError, 'unexpected end of expression' unless token

      case token.type
      when :number
        consume
        CoronToEme::Literal.new(token.text.to_i)
      when :string
        consume
        CoronToEme::Literal.new(token.text)
      when :name
        consume
        CoronToEme::Name.new(token.text)
      when :lparen
        parse_parenthesized
      when :lbracket
        consume
        values = []
        until peek&.type == :rbracket
          values << parse_expression
          consume if peek&.type == :comma
        end
        consume
        CoronToEme::Apply.new(CoronToEme::Name.new('list'), values)
      else
        raise ArgumentError, "unexpected token: #{token.text.inspect}"
      end
    end

    def parse_parenthesized
      consume(:lparen)
      items = split_top_level(:comma)
      consume(:rparen)

      if items.length == 1
        colon = split_top_level_in(items.first, :colon)
        if colon.length == 2
          left = colon[0].reject { |token| token.type == :other }
          right = colon[1]
          if left.length == 1 && left.first.type == :name
            body = Parser.new(right).parse
            return CoronToEme::Lambda.new([left.first.text], body)
          end
        end
        if colon.length == 3
          start_value = Parser.new(colon[0]).parse
          stop_value = Parser.new(colon[1]).parse
          step_value = Parser.new(colon[2]).parse
          return CoronToEme::Apply.new(CoronToEme::Name.new('range'), [start_value, stop_value, step_value])
        end
      end

      parse_commas(items)
    end

    def parse_commas(items)
      bindings = []
      branches = []

      items.each do |item|
        next if item.empty?

        colon = split_top_level_in(item, :colon)
        if colon.length == 2
          left = colon[0]
          next if colon[1].empty?

          right_tokens = colon[1]
          right = Parser.new(right_tokens).parse
          let_binding = left.first&.text == 'let'
          if let_binding
            binding_parser = Parser.new(right_tokens)
            binding_node = binding_parser.parse
            if binding_node.is_a?(CoronToEme::Binary) && binding_node.op == '='
              bindings << CoronToEme::Binding.new(binding_node.left.name, binding_node.right)
            end
          else
            condition = Parser.new(left).parse
            branches << CoronToEme::Branch.new(condition, right)
          end
        elsif item.length == 1
          next
        else
          node = Parser.new(item).parse
          return node
        end
      end

      body = if branches.empty?
               nil
             else
               CoronToEme::Case.new(branches)
             end
      body = CoronToEme::Let.new(bindings, body) unless bindings.empty?
      body || Literal.new(nil)
    end

    def split_top_level(type)
      parts = []
      current = []
      depth = 0
      while peek
        token = peek
        if token.type == :lparen
          depth += 1
          consume
          current << token
        elsif token.type == :rparen
          break if depth.zero?

          depth -= 1
          consume
          current << token
        else
          consume
          if depth.zero? && token.type == type
            parts << current
            current = []
          else
            current << token
          end
        end
      end
      parts << current unless parts.empty? && current.empty?
      parts
    end

    def split_top_level_in(tokens, type)
      parser = self.class.new(tokens)
      parts = [[]]
      depth = 0
      tokens.each do |token|
        if token.type == :lparen
          depth += 1
        elsif token.type == :rparen
          depth -= 1
        elsif depth.zero? && token.type == type
          parts << []
          next
        end
        parts.last << token
      end
      parts
    end

    def atom_start?(token)
      token && [:number, :string, :name, :lparen, :lbracket].include?(token.type)
    end

    def peek
      @tokens[@index]
    end

    def consume(type = nil)
      token = @tokens[@index]
      raise ArgumentError, "expected #{type}, got #{token&.text.inspect}" if type && token&.type != type

      @index += 1
      token
    end
  end

  def parse(source)
    Parser.new(tokenize(source)).parse
  end

  def emit(node)
    case node
    when Literal
      if node.value.nil?
        'nil'
      elsif node.value.is_a?(String)
        '"' + node.value.gsub('\\', '\\\\\\\\').gsub('"', '\\\\"') + '"'
      else
        node.value.to_s
      end
    when Name
      node.name
    when Unary
      "(#{emit(node.value)} #{node.op})"
    when Binary
      op = node.op == '%' ? 'mod' : node.op
      "(#{emit(node.left)} #{emit(node.right)} #{op})"
    when Apply
      if node.function.name == 'map' && node.arguments.length == 2
        function = emit(node.arguments[0])
        input = emit(node.arguments[1])
        return "(#{input} #{function} map)"
      end
      arguments = node.arguments.map { |argument| emit(argument) }.join(' ')
      "(#{arguments} #{node.function.name})"
    when Lambda
      parameters = node.parameters.dup
      body = node.body
      while body.is_a?(Lambda)
        parameters.concat(body.parameters)
        body = body.body
      end
      parameters = parameters.map { |parameter| "=#{parameter} ->" }.join(' ')
      "(#{parameters} #{emit(body)})"
    when Let
      bindings = node.bindings.map { |binding| "#{emit(binding.value)} -> >#{binding.name}" }.join("\n")
      body = emit(node.body)
      ["let", bindings, body].reject(&:empty?).join("\n")
    when Case
      branches = node.branches.map do |branch|
        "#{emit(branch.condition)} -> #{emit(branch.value)}"
      end
      ["case^", *branches].join("\n")
    else
      raise ArgumentError, "cannot emit #{node.class}"
    end
  end
end

if $PROGRAM_NAME == __FILE__
  input = ARGV[0]
  abort "usage: ruby coron_to_eme.rb input.coron [output.eme]" unless input

  output = ARGV[1] || input.sub(/\.coron\z/, '.eme')
  source = File.read(input, encoding: Encoding::UTF_8)
  File.write(output, CoronToEme.transpile(source) << "\n", encoding: Encoding::UTF_8)
  puts output
end
