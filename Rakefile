# frozen_string_literal: true

require "rspec/core/rake_task"

RSpec::Core::RakeTask.new(:spec)

task default: :spec

desc "Run a simple test"
task :test do
  require_relative "lib/ruby049"

  puts "Testing Ruby 0.49 interpreter..."
  puts

  # Test basic expressions
  tests = [
    ["1 + 2", 3],
    ["3 * 4", 12],
    ["10 / 3", 3],
    ["2 ** 10", 1024],
    ['"hello".length', 5],
    ["[1,2,3].length", 3],
  ]

  passed = 0
  failed = 0

  tests.each do |code, expected|
    result = Ruby049.run(code)
    actual = result.respond_to?(:value) ? result.value : result

    if actual == expected
      puts "✓ #{code} => #{actual}"
      passed += 1
    else
      puts "✗ #{code} => #{actual} (expected #{expected})"
      failed += 1
    end
  end

  puts
  puts "#{passed} passed, #{failed} failed"
end

desc "Run the REPL"
task :repl do
  require_relative "lib/ruby049"

  interpreter = Ruby049::Interpreter.new

  puts "Ruby 0.49 REPL (type 'exit' to quit)"
  puts

  loop do
    print "ruby049> "
    line = $stdin.gets
    break if line.nil? || line.strip == "exit"

    begin
      result = interpreter.run(line)
      puts "=> #{result.inspect}"
    rescue Ruby049::Error => e
      puts "Error: #{e.message}"
    end
  end
end
