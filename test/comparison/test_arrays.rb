# Test array operations
print("=== Arrays ===\n")

a = [1, 2, 3, 4, 5]
print("length: ")
a.length.print
print("\n")

print("a[0]: ")
a[0].print
print("\n")

print("a[-1]: ")
a[-1].print
print("\n")

print("reverse: ")
r = a.reverse
do r.each using x
  x.print
  print(" ")
end
print("\n")

print("push 6: ")
a.push(6)
a.length.print
print("\n")

print("pop: ")
a.pop.print
print("\n")

print("join with -: ")
[1,2,3].join("-").print
print("\n")
