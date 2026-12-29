# frozen_string_literal: true

require "test_helper"

module SmartTodo
  class CommentParserTest < Minitest::Test
    def test_parse_one_todo_with_single_line_comment
      ruby_code = <<~RUBY
        # TODO(on: date('2019-08-04'), to: 'john@example.com')
        #   Remove this code once done
        def hello
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal(1, todo.size)
      assert_equal("Remove this code once done\n", todo[0].comment)
    end

    def test_parse_multiple_todo_with_single_line_comment
      ruby_code = <<~RUBY
        # TODO(on: date('2019-08-04'), to: 'john@example.com')
        #   Remove this code once done
        def hello
        end

        # TODO(on: date('2019-08-04'), to: 'john@example.com')
        #   Remove this code once done
        def bar
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal(2, todo.size)
      assert_equal("Remove this code once done\n", todo[0].comment)
      assert_equal("Remove this code once done\n", todo[1].comment)
    end

    def test_parse_one_todo_with_multi_line_comment
      ruby_code = <<~RUBY
        # TODO(on: date('2019-08-04'), to: 'john@example.com')
        #   Remove this code once done
        #   This is important
        #   Please don't disappoint me
        def hello
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal(1, todo.size)
      assert_equal(<<~EOM, todo[0].comment)
        Remove this code once done
        This is important
        Please don't disappoint me
      EOM
    end

    def test_parse_multiple_todo_with_multi_line_comment
      ruby_code = <<~RUBY
        # TODO(on: date('2019-08-04'), to: 'john@example.com')
        #   Remove this code once done
        #   This is important
        #   Please don't disappoint me
        def hello
        end

        # TODO(on: date('2019-08-04'), to: 'john@example.com')
        #   Hello World
        #   Good Bye!
        def bar
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal(2, todo.size)
      assert_equal(<<~EOM, todo[0].comment)
        Remove this code once done
        This is important
        Please don't disappoint me
      EOM
      assert_equal(<<~EOM, todo[1].comment)
        Hello World
        Good Bye!
      EOM
    end

    def test_parse_no_todo
      ruby_code = <<~RUBY
        # This is a regular comment
        def hello
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_empty(todo)
    end

    def test_parse_todo_with_no_comment
      ruby_code = <<~RUBY
        # TODO(on: date('2019-08-04'), to: 'john@example.com')
        def hello
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal(1, todo.size)
      assert_equal("", todo[0].comment)
    end

    def test_parse_todo_with_comment_on_the_same_line
      ruby_code = <<~RUBY
        # TODO(on: date('2019-08-04'), to: 'john@example.com') Remove this code once done
        def hello
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal(1, todo.size)
      assert_equal("Remove this code once done\n", todo[0].comment)
    end

    def test_parse_todo_with_comment_on_the_same_line_after_a_colon
      ruby_code = <<~RUBY
        # TODO(on: date('2019-08-04'), to: 'john@example.com'): Remove this: it is unused
        def hello
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal("Remove this: it is unused\n", todo[0].comment)
    end

    def test_parse_todo_with_a_colon_and_comment_below
      ruby_code = <<~RUBY
        # TODO(on: date('2019-08-04'), to: 'john@example.com'):
        #   Remove this code once done
        def hello
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal("Remove this code once done\n", todo[0].comment)
    end

    def test_parse_todo_with_comment_on_the_same_line_and_below
      ruby_code = <<~RUBY
        # TODO(on: date('2019-08-04'), to: 'john@example.com') Remove this code
        #   once it is unused
        # This is a regular comment
        def hello
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal("Remove this code\nonce it is unused\n", todo[0].comment)
    end

    def test_parse_todo_with_parentheses_and_multibyte_characters
      ruby_code = <<~RUBY
        # TODO(on: date('2019-08-04'), to: 'josé (admin)@example.com') Don't keep José's (old) code
        def hello
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal(["josé (admin)@example.com"], todo[0].assignees)
      assert_equal("Don't keep José's (old) code\n", todo[0].comment)
    end

    [
      "- remove this code",
      "-- remove this code",
      "* remove this code",
      "/ remove this code",
      "[cleanup] remove this code",
      "if this is unused, remove it",
      "&& notify(to: 'jane@example.com')",
      "{ remove this code }",
      "do this first",
      "||= is slower here",
      "# remove this code",
    ].each do |text|
      define_method("test_parse_todo_followed_by_text_that_is_also_ruby: #{text}") do
        todo = CommentParser.parse("# TODO(on: date('2019-08-04'), to: 'john@example.com') #{text}\n")

        assert_equal([:date], todo[0].events.map(&:method_name))
        assert_equal(["john@example.com"], todo[0].assignees)
        assert_equal("#{text}\n", todo[0].comment)
      end
    end

    def test_parse_todo_followed_by_a_period
      todo = CommentParser.parse("# TODO(on: date('2019-08-04'), to: 'john@example.com'). Remove this code\n")

      assert_equal([:date], todo[0].events.map(&:method_name))
      assert_equal(["john@example.com"], todo[0].assignees)
      assert_equal("Remove this code\n", todo[0].comment)
    end

    def test_parse_todo_without_a_closing_parenthesis
      todo = CommentParser.parse("# TODO(on: date('2019-08-04'), to: 'john@example.com'\n")

      assert_equal(["john@example.com"], todo[0].assignees)
      assert_equal("", todo[0].comment)
    end

    def test_parse_todo_with_unindented_comment
      ruby_code = <<~RUBY
        # TODO(on: date('2019-08-04'), to: 'john@example.com')
        # Oups comment is not indented to the TODO
        def hello
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal(1, todo.size)
      assert_equal("", todo[0].comment)
    end

    def test_parse_todo_with_weird_comment_indentation
      ruby_code = <<~RUBY
        # TODO(on: date('2019-08-04'), to: 'john@example.com')
        #bla
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal(1, todo.size)
      assert_equal("", todo[0].comment)
    end

    def test_parse_todo_with_nothing_else
      ruby_code = <<~RUBY
        # TODO(on: date('2019-08-04'), to: 'john@example.com')
        #   The rest of the file is completely empty
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal(1, todo.size)
      assert_equal("The rest of the file is completely empty\n", todo[0].comment)
    end

    def test_parse_no_comment_at_all
      ruby_code = <<~RUBY
        def hello
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_empty(todo)
    end

    def test_parse_todo_and_creates_metadata
      ruby_code = <<~RUBY
        # TODO(on: date('2019-08-04'), to: 'john@example.com')
        def hello
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal(:date, todo[0].events[0].method_name)
      assert_equal(["john@example.com"], todo[0].assignees)
    end

    def test_parse_fixme_and_creates_metadata
      ruby_code = <<~RUBY
        # FIXME(on: date('2019-08-04'), to: 'john@example.com')
        def hello
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal(:date, todo[0].events[0].method_name)
      assert_equal(["john@example.com"], todo[0].assignees)
    end

    def test_parse_optimize_and_creates_metadata
      ruby_code = <<~RUBY
        # OPTIMIZE(on: date('2019-08-04'), to: 'john@example.com')
        def hello
        end
      RUBY

      todo = CommentParser.parse(ruby_code)
      assert_equal(:date, todo[0].events[0].method_name)
      assert_equal(["john@example.com"], todo[0].assignees)
    end
  end
end
