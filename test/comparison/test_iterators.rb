# Test iterators
print("=== Iterators ===\n")

print("times: ")
do 5.times using i
  i.print
  print(" ")
end
print("\n")

print("upto: ")
do 1.upto(5) using i
  i.print
  print(" ")
end
print("\n")

print("downto: ")
do 5.downto(1) using i
  i.print
  print(" ")
end
print("\n")

print("each on array: ")
do [10, 20, 30].each using x
  x.print
  print(" ")
end
print("\n")

print("step: ")
do 0.step(10, 2) using i
  i.print
  print(" ")
end
print("\n")
