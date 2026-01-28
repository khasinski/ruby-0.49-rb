# Iterators in Ruby 0.49
# Note the "do ... using var" syntax for blocks!

# Using times
print("Counting with times:\n")
do 5.times using i
  print(i, " ")
end do
print("\n")

# Using each on array
print("\nIterating array:\n")
arr = [1, 2, 3, 4, 5]
do arr.each using x
  print(x * x, " ")
end do
print("\n")

# Using upto
print("\nUsing upto:\n")
do 1.upto(5) using n
  print(n, " ")
end do
print("\n")
