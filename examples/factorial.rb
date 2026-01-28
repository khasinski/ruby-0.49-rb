# Factorial in Ruby 0.49

def factorial(n)
  if n <= 1 then
    return 1
  end if
  n * factorial(n - 1)
end def

# Calculate and print
print("5! = ")
factorial(5).print
print("\n")

print("10! = ")
factorial(10).print
print("\n")
