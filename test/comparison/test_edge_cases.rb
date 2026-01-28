# Test edge cases
print("=== Edge Cases ===\n")

# Negative array index
print("a[-1]: ")
a = [1, 2, 3]
a[-1].print
print("\n")

# Empty array
print("empty length: ")
[].length.print
print("\n")

# String * 0
print("str * 0: '")
("abc" * 0).print
print("'\n")

# Division
print("7 / 2: ")
(7 / 2).print
print("\n")

# Modulo negative
print("-7 % 3: ")
((-7) % 3).print
print("\n")

# Nested array
print("nested: ")
a = [[1, 2], [3, 4]]
a[0][1].print
print("\n")

# Chained method calls
print("chained: ")
"hello".toupper.length.print
print("\n")

# Boolean in if
print("0 is truthy: ")
if 0
  print("yes")
else
  print("no")
end if
print("\n")

# Empty string is truthy
print("'' is truthy: ")
if ""
  print("yes")
else
  print("no")
end if
print("\n")
