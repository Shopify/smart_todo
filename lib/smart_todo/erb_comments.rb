# frozen_string_literal: true

module SmartTodo
  # Turns an ERB template into Ruby source made only of the template's comments, so that TODOs
  # in templates are parsed in the same way as the ones in Ruby files. Each comment stays on the
  # line it has in the template.
  #
  # The code around the comments is left out because a tag is often not valid Ruby on its own.
  module ErbComments
    # `<%%` is not a tag, it outputs a literal `<%`.
    TAG_PATTERN = /<%(?!%)(#)?(.*?)-?%>/m
    TODO_PATTERN = /\A\s*(?:#{CommentParser::SUPPORTED_TAGS.join("|")})\(/

    class << self
      # @param template [String]
      # @return [String]
      def to_ruby(template)
        lines = []

        template.scan(TAG_PATTERN) do |marker, body|
          before = Regexp.last_match.pre_match
          comments = marker ? comment_tag(body, before[/[^\n]*\z/].length + "<%#".length) : ruby_comments(body)

          comments.each do |offset, comment|
            # A second comment on the same line moves down, as a line of Ruby can only have one.
            lines[[before.count("\n") + offset, lines.length].max] = comment
          end
        end

        lines.join("\n")
      end

      private

      def ruby_comments(body)
        Prism.parse_comments(body).grep(Prism::InlineComment).map do |comment|
          [comment.location.start_line - 1, comment.location.slice.rstrip]
        end
      end

      # The body of `<%# %>` is plain text, so each of its lines becomes a Ruby comment. Lines are
      # shifted so that the TODO comes right after `# `, and keep their indentation relative to it.
      def comment_tag(body, column)
        lines = (" " * column + body).lines(chomp: true)
        todo = lines.find { |line| line.match?(TODO_PATTERN) }
        indent = todo ? todo[/\A\s*/].length : column + 1

        lines.each_with_index.map do |line, offset|
          [offset, "# #{line.sub(/\A\s{0,#{indent}}/, "")}".rstrip]
        end
      end
    end
  end
end
