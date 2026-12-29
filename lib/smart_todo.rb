# frozen_string_literal: true

require "prism"
require "smart_todo/version"
require "smart_todo/events"

module SmartTodo
  autoload :SlackClient,              "smart_todo/slack_client"
  autoload :CLI,                      "smart_todo/cli"
  autoload :Todo,                     "smart_todo/todo"
  autoload :CommentParser,            "smart_todo/comment_parser"
  autoload :ErbComments,              "smart_todo/erb_comments"
  autoload :HttpClientBuilder,        "smart_todo/http_client_builder"

  module Dispatchers
    autoload :Base,                   "smart_todo/dispatchers/base"
    autoload :Slack,                  "smart_todo/dispatchers/slack"
    autoload :Output,                 "smart_todo/dispatchers/output"
  end
end
