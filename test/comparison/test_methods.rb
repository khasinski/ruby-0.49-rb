# Test methods/functions
print("=== Methods ===\n")

def add(a, b)
  a + b
end def

def factorial(n)
  if n <= 1
    1
  else
    n * factorial(n - 1)
  end if
end def

def greet(name)
  "Hello, " + name
end def

print("add(3, 4) = ")
add(3, 4).print
print("\n")

print("factorial(5) = ")
factorial(5).print
print("\n")

print("greet: ")
greet("Ruby").print
print("\n")
