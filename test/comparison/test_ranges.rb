# Test ranges
print("=== Ranges ===\n")

print("range each: ")
do (1..5).each using i
  i.print
  print(" ")
end
print("\n")

print("range start: ")
r = 3..7
r.start.print
print("\n")

print("range match 5: ")
if r =~ 5
  print("yes")
else
  print("no")
end if
print("\n")

print("range match 10: ")
if r =~ 10
  print("yes")
else
  print("no")
end if
print("\n")
