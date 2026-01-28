# Test comparison operators (Ruby 0.49 returns RHS when true)
print("=== Comparison ===\n")

print("3 < 5 = ")
r = 3 < 5
if r
  r.print
else
  print("nil")
end if
print("\n")

print("5 < 3 = ")
r = 5 < 3
if r
  r.print
else
  print("nil")
end if
print("\n")

print("5 > 3 = ")
r = 5 > 3
if r
  r.print
else
  print("nil")
end if
print("\n")

print("3 <= 3 = ")
r = 3 <= 3
if r
  r.print
else
  print("nil")
end if
print("\n")

print("5 == 5 = ")
r = 5 == 5
if r
  r.print
else
  print("nil")
end if
print("\n")

print("5 <=> 3 = ")
(5 <=> 3).print
print("\n")

print("3 <=> 5 = ")
(3 <=> 5).print
print("\n")

print("5 <=> 5 = ")
(5 <=> 5).print
print("\n")
