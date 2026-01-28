# frozen_string_literal: true

require "spec_helper"

RSpec.describe Ruby049::Evaluator::Evaluator do
  def evaluate(source)
    Ruby049.run(source)
  end

  def value_of(result)
    case result
    when Ruby049::Runtime::RubyFixnum then result.value
    when Ruby049::Runtime::RubyFloat then result.value
    when Ruby049::Runtime::RubyString then result.value
    when Ruby049::Runtime::RubyNil then nil
    else result
    end
  end

  describe "literals" do
    it "evaluates integers" do
      expect(value_of(evaluate("42"))).to eq(42)
    end

    it "evaluates floats" do
      expect(value_of(evaluate("3.14"))).to eq(3.14)
    end

    it "evaluates strings" do
      expect(value_of(evaluate('"hello"'))).to eq("hello")
    end

    it "evaluates nil" do
      expect(evaluate("nil")).to be_a(Ruby049::Runtime::RubyNil)
    end
  end

  describe "arithmetic" do
    it "evaluates addition" do
      expect(value_of(evaluate("1 + 2"))).to eq(3)
    end

    it "evaluates subtraction" do
      expect(value_of(evaluate("5 - 3"))).to eq(2)
    end

    it "evaluates multiplication" do
      expect(value_of(evaluate("4 * 5"))).to eq(20)
    end

    it "evaluates division" do
      expect(value_of(evaluate("10 / 3"))).to eq(3)
    end

    it "evaluates modulo" do
      expect(value_of(evaluate("10 % 3"))).to eq(1)
    end

    it "evaluates power" do
      expect(value_of(evaluate("2 ** 10"))).to eq(1024)
    end

    it "respects operator precedence" do
      expect(value_of(evaluate("2 + 3 * 4"))).to eq(14)
      expect(value_of(evaluate("(2 + 3) * 4"))).to eq(20)
    end
  end

  describe "comparison" do
    it "evaluates ==" do
      expect(evaluate("1 == 1").truthy?).to be true
      expect(evaluate("1 == 2").truthy?).to be false
    end

    it "evaluates <" do
      expect(evaluate("1 < 2").truthy?).to be true
      expect(evaluate("2 < 1").truthy?).to be false
    end
  end

  describe "variables" do
    it "assigns and retrieves local variables" do
      expect(value_of(evaluate("x = 42; x"))).to eq(42)
    end

    it "assigns and retrieves global variables" do
      expect(value_of(evaluate("$x = 42; $x"))).to eq(42)
    end
  end

  describe "control flow" do
    it "evaluates if/then/end" do
      expect(value_of(evaluate("if 1 then 42 end"))).to eq(42)
    end

    it "evaluates if/else" do
      expect(value_of(evaluate("if nil then 1 else 2 end"))).to eq(2)
    end

    it "evaluates while" do
      code = "x = 0; while x < 5; x = x + 1; end; x"
      expect(value_of(evaluate(code))).to eq(5)
    end
  end

  describe "strings" do
    it "concatenates strings" do
      expect(value_of(evaluate('"hello" + " world"'))).to eq("hello world")
    end

    it "gets string length" do
      expect(value_of(evaluate('"hello".length'))).to eq(5)
    end
  end

  describe "arrays" do
    it "creates arrays" do
      result = evaluate("[1, 2, 3]")
      expect(result).to be_a(Ruby049::Runtime::RubyArray)
      expect(result.length).to eq(3)
    end

    it "accesses array elements" do
      expect(value_of(evaluate("[1, 2, 3][1]"))).to eq(2)
    end

    it "gets array length" do
      expect(value_of(evaluate("[1, 2, 3].length"))).to eq(3)
    end
  end

  describe "methods" do
    it "defines and calls methods" do
      code = <<~RUBY
        def double(n)
          n * 2
        end
        double(21)
      RUBY
      expect(value_of(evaluate(code))).to eq(42)
    end

    it "handles recursion" do
      code = <<~RUBY
        def factorial(n)
          if n <= 1 then
            return 1
          end
          n * factorial(n - 1)
        end
        factorial(5)
      RUBY
      expect(value_of(evaluate(code))).to eq(120)
    end
  end
end
