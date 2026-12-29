# frozen_string_literal: true

module SmartTodo
  class Todo
    attr_reader :filepath, :comment, :indent
    attr_reader :events, :assignees, :errors
    attr_accessor :context

    def initialize(source, filepath = "-e")
      @filepath = filepath
      @comment = +""
      @indent = source[/^#(\s+)/, 1].length

      @events = []
      @assignees = []
      @context = nil
      @errors = []

      parse(source[(indent + 1)..])
    end

    def <<(source)
      comment << source
    end

    class CallNode
      attr_reader :method_name, :arguments, :location

      def initialize(method_name, arguments, location)
        @arguments = arguments
        @method_name = method_name
        @location = location
      end
    end

    class Compiler < Prism::Compiler
      attr_reader :metadata

      def initialize(metadata)
        super()
        @metadata = metadata
      end

      def visit_call_node(node)
        CallNode.new(node.name, visit_all(node.arguments&.arguments || []), node.location)
      end

      def visit_integer_node(node)
        node.value
      end

      def visit_keyword_hash_node(node)
        node.elements.each do |element|
          next unless (key = element.key).is_a?(Prism::SymbolNode)

          case key.unescaped.to_sym
          when :on
            value = visit(element.value)

            if value.is_a?(CallNode)
              if value.arguments.all? { |arg| arg.is_a?(Integer) || arg.is_a?(String) }
                metadata.events << value
              else
                metadata.errors << "Incorrect `:on` event format: #{value.location.slice}"
              end
            else
              metadata.errors << "Incorrect `:on` event format: #{value.inspect}"
            end
          when :to
            metadata.assignees << visit(element.value)
          when :context
            value = visit(element.value)

            unless value.is_a?(String)
              metadata.errors << "Incorrect `:context` format: expected string value"
              next
            end

            unless value =~ %r{^([^/]+)/([^#]+)#(\d+)$}
              metadata.errors << "Incorrect `:context` format: expected \"org/repo#issue_number\""
              next
            end

            org = ::Regexp.last_match(1)
            repo = ::Regexp.last_match(2)
            issue_number = ::Regexp.last_match(3)

            if org.empty? || repo.empty?
              metadata.errors << "Incorrect `:context` format: org and repo cannot be empty"
            else
              metadata.context = CallNode.new(:issue, [org, repo, issue_number], element.value.location)
            end
          end
        end
      end

      def visit_string_node(node)
        node.unescaped
      end
    end

    private

    def parse(source)
      call, text = split_call_and_text(source)
      Prism.parse(call).value.statements.body.first.accept(Compiler.new(self))

      text = text.strip.sub(/\A[:.](\s+|\z)/, "")
      self << "#{text}\n" unless text.empty?
    end

    # The text after the call isn't Ruby, so it is split off before parsing. Parsed together,
    # `TODO(...) - remove this` would be a subtraction.
    def split_call_and_text(source)
      depth = 0

      Prism.lex(source).value.each do |token, _|
        case token.type
        when :PARENTHESIS_LEFT, :PARENTHESIS_LEFT_PARENTHESES
          depth += 1
        when :PARENTHESIS_RIGHT
          depth -= 1
          call_end = token.location.end_offset
          return [source.byteslice(0, call_end), source.byteslice(call_end..)] if depth.zero?
        end
      end

      [source, ""]
    end
  end
end
