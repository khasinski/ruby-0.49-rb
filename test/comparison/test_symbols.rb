# Test symbols and :: operator
print("=== Symbols ===\n")

# Symbol to_s returns a number (ID)
print("symbol to_s is number: ")
s = \hello.to_s
if s.to_i > 0
  print("yes")
else
  print("no")
end if
print("\n")

# :: operator creates array
print(":: operator: ")
pair = \name :: "Ruby"
pair.length.print
print(" elements\n")

print("pair[1]: ")
pair[1].print
print("\n")

# Symbol equality
print("symbol ==: ")
if \foo == \foo
  print("yes")
else
  print("no")
end if
print("\n")

print("symbol != other: ")
if \foo == \bar
  print("yes")
else
  print("no")
end if
print("\n")

# Assoc lookup with symbols
arr = [\a :: 1, \b :: 2, \c :: 3]
print("assoc a: ")
found = arr.assoc(\a)
if found
  found[1].print
else
  print("nil")
end if
print("\n")

print("assoc b: ")
found = arr.assoc(\b)
if found
  found[1].print
else
  print("nil")
end if
print("\n")

print("assoc x: ")
found = arr.assoc(\x)
if found
  found[1].print
else
  print("nil")
end if
print("\n")
