# FizzBuzz in Ruby 0.49 syntax
# Note the differences from modern Ruby:
# - Constants use % prefix: %MAX
# - $\ is the output record separator
# - for loops (no .each yet!)
# - end tags: end if, end for

%MAX = 100

# Set output record separator to newline
$\ = "\n"

for num in 1..%MAX
  if a = 0 == num % 3 then
    "Fizz".print
  end if

  if b = 0 == num % 5 then
    "Buzz".print
  end if

  unless a || b then
    num.print
  end unless
end for
