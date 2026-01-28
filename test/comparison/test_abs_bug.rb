# Test abs bug (Ruby 0.49 has a bug that returns tagged pointer)
print("=== Abs Bug ===\n")

print("(-5).abs = ")
(-5).abs.print
print("\n")

print("(-3).abs = ")
(-3).abs.print
print("\n")

print("(-10).abs = ")
(-10).abs.print
print("\n")

print("0.abs = ")
0.abs.print
print("\n")

print("5.abs = ")
5.abs.print
print("\n")
