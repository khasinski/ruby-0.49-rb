# Test miscellaneous features
print("=== Misc ===\n")

# String escape sequences
print("escapes: ")
print("a\tb\nc")
print("\n")

# Nested method calls
print("nested calls: ")
def double(x)
  x * 2
end def
def add_one(x)
  x + 1
end def
add_one(double(5)).print
print("\n")

# Array with expressions
print("array expr: ")
a = [1+1, 2*2, 3**2]
a[2].print
print("\n")

# Method returning array
def make_pair(a, b)
  [a, b]
end def
print("pair: ")
p = make_pair(10, 20)
p[0].print
print(",")
p[1].print
print("\n")

# Multiple returns via array
def divmod(a, b)
  [a / b, a % b]
end def
print("divmod: ")
r = divmod(17, 5)
r[0].print
print(",")
r[1].print
print("\n")
