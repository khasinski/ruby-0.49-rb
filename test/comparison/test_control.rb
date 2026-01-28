# Test control flow
print("=== Control Flow ===\n")

print("if true: ")
if 1
  print("yes")
end if
print("\n")

print("if false: ")
if nil
  print("yes")
else
  print("no")
end if
print("\n")

print("while loop: ")
i = 0
while i < 5
  i.print
  print(" ")
  i = i + 1
end while
print("\n")

print("for loop: ")
for i in [1, 2, 3]
  i.print
  print(" ")
end for
print("\n")
