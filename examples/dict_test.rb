# Test Dict (Hash) methods

print("Testing Dict methods:\n\n")

# Create a dict using brace syntax
d = {\a => 1, \b => 2, \c => 3}

print("Dict: ")
d.to_s.print
print("\n")

print("Keys: ")
d.keys.to_s.print
print("\n")

print("Values: ")
d.values.to_s.print
print("\n")

print("Length: ")
d.length.print
print("\n")

print("has_key(b): ")
if d.has_key(\b)
  print("1")
else
  print("nil")
end if
print("\n")

print("has_value(2): ")
if d.has_value(2)
  print("1")
else
  print("nil")
end if
print("\n")

print("Each pair: ")
do d.each_pair using pair
  pair[0].print
  print("=")
  pair[1].print
  print(" ")
end
print("\n")

print("\nAll Dict tests passed!\n")
