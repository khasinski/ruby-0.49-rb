# Test truthiness edge cases
print("=== Truthiness ===\n")

# 0 is truthy in Ruby 0.49
print("0: ")
if 0
  print("truthy")
else
  print("falsy")
end if
print("\n")

# Empty array
print("[]: ")
if []
  print("truthy")
else
  print("falsy")
end if
print("\n")

# Empty dict
print("{}: ")
if {}
  print("truthy")
else
  print("falsy")
end if
print("\n")

# nil is falsy
print("nil: ")
if nil
  print("truthy")
else
  print("falsy")
end if
print("\n")

# 1 is truthy
print("1: ")
if 1
  print("truthy")
else
  print("falsy")
end if
print("\n")

# -1 is truthy
print("-1: ")
if -1
  print("truthy")
else
  print("falsy")
end if
print("\n")
