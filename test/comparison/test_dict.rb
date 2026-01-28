# Test Dict (Hash) operations
print("=== Dict ===\n")

d = {\a => 1, \b => 2, \c => 3}

print("length: ")
d.length.print
print("\n")

print("d[a]: ")
d[\a].print
print("\n")

print("d[b]: ")
d[\b].print
print("\n")

print("has_key a: ")
if d.has_key(\a)
  print("yes")
else
  print("no")
end if
print("\n")

print("has_key x: ")
if d.has_key(\x)
  print("yes")
else
  print("no")
end if
print("\n")

print("keys count: ")
d.keys.length.print
print("\n")

print("values count: ")
d.values.length.print
print("\n")
