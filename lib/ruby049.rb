# frozen_string_literal: true

# Ruby 0.49 interpreter implemented in modern Ruby
# A faithful recreation of Matz's original Ruby from 1994

require_relative 'ruby049/version'
require_relative 'ruby049/token'
require_relative 'ruby049/lexer/lexer'
require_relative 'ruby049/ast/nodes'
require_relative 'ruby049/parser/parser'
require_relative 'ruby049/runtime/value'
require_relative 'ruby049/runtime/runtime'
require_relative 'ruby049/evaluator/evaluator'

module Ruby049
  class Error < StandardError; end
  class SyntaxError < Error; end
  class RuntimeError < Error; end

  class << self
    def run(source, filename: "(eval)")
      interpreter = Interpreter.new
      interpreter.run(source, filename: filename)
    end

    def run_file(path)
      source = File.read(path)
      run(source, filename: path)
    end
  end

  class Interpreter
    attr_reader :runtime

    def initialize
      @runtime = Runtime::Runtime.new
    end

    def run(source, filename: "(eval)")
      lexer = Lexer::Lexer.new(source, filename)
      parser = Parser::Parser.new(lexer)
      ast = parser.parse
      evaluator = Evaluator::Evaluator.new(@runtime)
      evaluator.evaluate(ast)
    end
  end
end
