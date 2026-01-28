# frozen_string_literal: true

require "spec_helper"

RSpec.describe Ruby049::Lexer::Lexer do
  def lex(source)
    lexer = Ruby049::Lexer::Lexer.new(source)
    tokens = []
    loop do
      token = lexer.next_token
      break if token.type == Ruby049::TokenType::EOF
      tokens << token
    end
    tokens
  end

  describe "keywords" do
    it "recognizes Ruby 0.49 keywords" do
      keywords = %w[class def end if then else elsif while for do using protect resque ensure]
      keywords.each do |kw|
        tokens = lex(kw)
        expect(tokens.length).to eq(1), "Expected 1 token for '#{kw}'"
        expect(tokens[0].value).to eq(kw)
      end
    end

    it "recognizes 'continue' (not 'next')" do
      tokens = lex("continue")
      expect(tokens[0].type).to eq(Ruby049::TokenType::CONTINUE)
    end

    it "recognizes 'resque' (not 'rescue')" do
      tokens = lex("resque")
      expect(tokens[0].type).to eq(Ruby049::TokenType::RESQUE)
    end
  end

  describe "numbers" do
    it "lexes integers" do
      tokens = lex("123")
      expect(tokens[0].type).to eq(Ruby049::TokenType::INTEGER)
      expect(tokens[0].value).to eq(123)
    end

    it "lexes floats" do
      tokens = lex("3.14")
      expect(tokens[0].type).to eq(Ruby049::TokenType::FLOAT)
      expect(tokens[0].value).to eq(3.14)
    end

    it "lexes hex numbers" do
      tokens = lex("0xff")
      expect(tokens[0].type).to eq(Ruby049::TokenType::INTEGER)
      expect(tokens[0].value).to eq(255)
    end
  end

  describe "strings" do
    it "lexes double-quoted strings" do
      tokens = lex('"hello"')
      expect(tokens[0].type).to eq(Ruby049::TokenType::STRING)
      expect(tokens[0].value).to eq("hello")
    end

    it "lexes single-quoted strings" do
      tokens = lex("'hello'")
      expect(tokens[0].type).to eq(Ruby049::TokenType::STRING)
      expect(tokens[0].value).to eq("hello")
    end

    it "handles escape sequences" do
      tokens = lex('"hello\\nworld"')
      expect(tokens[0].value).to eq("hello\nworld")
    end
  end

  describe "identifiers and variables" do
    it "lexes identifiers" do
      tokens = lex("foo bar")
      expect(tokens[0].type).to eq(Ruby049::TokenType::IDENTIFIER)
      expect(tokens[1].type).to eq(Ruby049::TokenType::IDENTIFIER)
    end

    it "lexes global variables" do
      tokens = lex("$foo")
      expect(tokens[0].type).to eq(Ruby049::TokenType::GVAR)
      expect(tokens[0].value).to eq("$foo")
    end

    it "lexes instance variables" do
      tokens = lex("@foo")
      expect(tokens[0].type).to eq(Ruby049::TokenType::IVAR)
      expect(tokens[0].value).to eq("@foo")
    end

    it "lexes constants with % prefix" do
      tokens = lex("%FOO")
      expect(tokens[0].type).to eq(Ruby049::TokenType::CONSTANT)
      expect(tokens[0].value).to eq("%FOO")
    end
  end

  describe "operators" do
    it "lexes comparison operators" do
      tokens = lex("== != <=> >= <=")
      types = tokens.map(&:type)
      expect(types).to include(
        Ruby049::TokenType::EQ,
        Ruby049::TokenType::NEQ,
        Ruby049::TokenType::CMP,
        Ruby049::TokenType::GEQ,
        Ruby049::TokenType::LEQ
      )
    end

    it "lexes logical operators" do
      tokens = lex("&& ||")
      expect(tokens[0].type).to eq(Ruby049::TokenType::AND)
      expect(tokens[1].type).to eq(Ruby049::TokenType::OR)
    end
  end

  describe "symbols" do
    it "lexes backslash symbol syntax" do
      tokens = lex("\\foo")
      expect(tokens[0].type).to eq(Ruby049::TokenType::BACKSLASH)
    end
  end
end
