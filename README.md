# Ruby 0.49 in Ruby

A bug-for-bug compatible implementation of Ruby 0.49 (1994) written in modern Ruby.

Ruby 0.49 was the first public release of Ruby, created by Yukihiro "Matz" Matsumoto. This project recreates that original interpreter using a hand-written recursive descent parser and tree-walking evaluator.

## Features

- **Bug-for-bug compatible** with the original Ruby 0.49
- Hand-written recursive descent parser (no parser generators)
- Tree-walking interpreter
- 23 comparison tests passing with identical output to real Ruby 0.49

## Installation

```bash
git clone https://github.com/khasinski/ruby-0.49-rb.git
cd ruby-0.49-rb
bundle install
```

## Usage

```bash
# Run a Ruby 0.49 script
ruby -Ilib bin/ruby049 examples/hello.rb

# Or use bundle exec
bundle exec ruby -Ilib bin/ruby049 examples/factorial.rb
```

## Ruby 0.49 Syntax

Ruby 0.49 has several syntax differences from modern Ruby:

### Constants use `%` prefix
```ruby
%PI = 3.14159
%MAX_SIZE = 100
print(%PI)
```

### Symbols use `\` prefix
```ruby
\name
\hello_world
```

### Class inheritance uses `:` not `<`
```ruby
class Dog : Animal
  def speak
    "Woof!"
  end def
end class
```

### Blocks use `do expr using var; body end`
```ruby
do [1, 2, 3].each using x
  x.print
end

do 5.times using i
  print(i)
end
```

### Exception handling uses `protect/resque/ensure`
```ruby
protect
  fail("something went wrong")
resque
  print("caught error: ")
  print($!)
ensure
  print("cleanup")
end
```

### Comparison operators return RHS when true
This enables chained comparisons:
```ruby
if 1 < x < 10
  print("x is between 1 and 10")
end if
```

### The `::` operator creates arrays
Used for keyword-style arguments:
```ruby
pair = \name :: "Ruby"  # Creates [\name, "Ruby"]
```

### Method definitions end with `end def`
```ruby
def factorial(n)
  if n <= 1
    1
  else
    n * factorial(n - 1)
  end if
end def
```

### `if` statements end with `end if`
```ruby
if condition
  do_something
else
  do_other
end if
```

## Examples

### Hello World
```ruby
print("Hello, World!\n")
```

### Factorial
```ruby
def factorial(n)
  if n <= 1
    1
  else
    n * factorial(n - 1)
  end if
end def

print("5! = ")
factorial(5).print
print("\n")
```

### Classes
```ruby
class Counter
  def init(start)
    @value = start
  end def

  def increment
    @value = @value + 1
  end def

  def value
    @value
  end def
end class

c = Counter.new
c.init(0)
c.increment
c.value.print
```

### Iterators
```ruby
# Using times
do 5.times using i
  i.print
  print(" ")
end

# Using each
do [1, 2, 3].each using x
  (x * x).print
  print("\n")
end
```

## Bug-for-Bug Compatibility

This implementation replicates several bugs from the original Ruby 0.49:

### `Fixnum#abs` bug
The original `abs` implementation has a bug that returns the tagged pointer value instead of the absolute value:
```ruby
(-5).abs   # Returns -9, not 5
(-10).abs  # Returns -19, not 10
5.abs      # Returns 11, not 5
```

### Symbol IDs
Symbols are represented as integer IDs internally, and `to_s` returns the ID:
```ruby
\hello.to_s  # Returns something like "5432", not "hello"
```

### C-style modulo
Uses truncated division (like C) instead of floored division:
```ruby
-7 % 3   # Returns -1, not 2
```

### Empty string is falsy
```ruby
if ""
  print("truthy")
else
  print("falsy")  # This prints
end if
```

### String methods modify in place
```ruby
s = "hello"
s.toupper    # s is now "HELLO"
s.reverse    # Returns "OLLEH"
```

## Running Comparison Tests

To verify compatibility with the real Ruby 0.49:

```bash
# Requires Ruby 0.49 compiled at ~/Projects/ruby-0.49/fixed/ruby
./test/comparison/run_comparison.sh
```

## Project Structure

```
├── bin/ruby049           # CLI entry point
├── lib/
│   ├── ruby049.rb        # Main module
│   └── ruby049/
│       ├── lexer/        # Tokenizer
│       ├── parser/       # Recursive descent parser
│       ├── ast/          # AST node definitions
│       ├── evaluator/    # Tree-walking interpreter
│       └── runtime/      # Built-in classes and methods
├── examples/             # Example Ruby 0.49 programs
├── test/comparison/      # Comparison tests against real Ruby 0.49
└── spec/                 # RSpec tests
```

## License

MIT

## Acknowledgments

- Yukihiro "Matz" Matsumoto for creating Ruby
- [sampersand/ruby-0.49](https://github.com/sampersand/ruby-0.49) for the reference implementation with modern compilation fixes
