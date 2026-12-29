# frozen_string_literal: true

require "test_helper"

module SmartTodo
  class ErbCommentsTest < Minitest::Test
    def test_comment_tag
      assert_todo_comment("Remove this\n", <<~ERB)
        <p>Hello</p>
        <%# TODO(on: date('2019-08-04'), to: 'john@example.com') %>
        <%#   Remove this %>
      ERB
    end

    def test_comment_tag_spanning_several_lines
      assert_todo_comment("Remove this\nonce it is unused\n", <<~ERB)
        <div>
          <%# TODO(on: date('2019-08-04'), to: 'john@example.com')
                Remove this
                once it is unused %>
        </div>
      ERB
    end

    def test_comment_tag_with_the_todo_below_the_opening
      assert_todo_comment("Remove this\n", <<~ERB)
        <div>
          <%#
            This partial is only used by the old page.
            TODO(on: date('2019-08-04'), to: 'john@example.com')
              Remove this
            This is a regular comment.
              So is this.
          -%>
        </div>
      ERB
    end

    def test_comment_tag_with_less_indented_text_below_the_todo
      assert_todo_comment("", <<~ERB)
        <%#
            TODO(on: date('2019-08-04'), to: 'john@example.com')
          This is a regular comment
        %>
      ERB
    end

    def test_ruby_comment_in_a_code_tag
      assert_todo_comment("Remove this\n", <<~ERB)
        <%
          # TODO(on: date('2019-08-04'), to: 'john@example.com')
          #   Remove this
          foo = "# not a comment"
        %>
        <%= foo %>
      ERB
    end

    def test_ruby_comments_in_consecutive_code_tags
      assert_todo_comment("Remove this\n", <<~ERB)
        <%- # TODO(on: date('2019-08-04'), to: 'john@example.com') -%>
        <%- #   Remove this -%>
      ERB
    end

    def test_ruby_comment_in_a_tag_that_is_not_valid_ruby_on_its_own
      assert_todo_comment("", <<~ERB)
        <% if foo # TODO(on: date('2019-08-04'), to: 'john@example.com') %>
          <p>Hello</p>
        <% end %>
      ERB
    end

    def test_several_todos_on_the_same_line
      todos = parse(<<~ERB)
        <%# TODO(on: date('2019-08-04'), to: 'john@example.com') %><%# TODO(on: date('2019-08-05'), to: 'jane@example.com') %>
      ERB

      assert_equal([["john@example.com"], ["jane@example.com"]], todos.map(&:assignees))
    end

    def test_comments_stay_on_their_line
      lines = ErbComments.to_ruby(<<~ERB).lines(chomp: true)
        <p>Hello</p>
        <%# first %>
        <% foo

           # second
        %>
        <%#
          third
        %>
        <% bar # fourth %>
      ERB

      assert_equal(["", "# first", "", "", "# second", "", "#", "# third", "", "# fourth"], lines)
    end

    def test_ignores_todos_that_are_not_in_a_tag
      assert_empty(parse(<<~ERB))
        # TODO(on: date('2019-08-04'), to: 'john@example.com')
        <!-- # TODO(on: date('2019-08-04'), to: 'john@example.com') -->
        <%%# TODO(on: date('2019-08-04'), to: 'john@example.com') %>
        <%= "# TODO(on: date('2019-08-04'), to: 'john@example.com')" %>
      ERB
    end

    def test_template_is_read_as_utf8_and_invalid_bytes_are_tolerated
      previous_verbose = $VERBOSE
      previous_encoding = Encoding.default_external
      $VERBOSE = nil
      Encoding.default_external = "US-ASCII"

      parser = CommentParser.new
      Tempfile.create(["file", ".erb"]) do |file|
        file.binmode
        file.write("<p>Jos\xE9</p>\n<%# TODO(on: date('2019-08-04'), to: 'john@example.com') %>\n<%#   市区町村名 %>\n")
        file.flush
        parser.parse_file(file.path)
      end

      assert_equal(["市区町村名\n"], parser.todos.map(&:comment))
    ensure
      Encoding.default_external = previous_encoding
      $VERBOSE = previous_verbose
    end

    private

    def parse(template)
      CommentParser.parse(ErbComments.to_ruby(template))
    end

    def assert_todo_comment(comment, template)
      todos = parse(template)

      assert_equal([["john@example.com"]], todos.map(&:assignees))
      assert_equal([[:date]], todos.map { |todo| todo.events.map(&:method_name) })
      assert_equal([comment], todos.map(&:comment))
    end
  end
end
