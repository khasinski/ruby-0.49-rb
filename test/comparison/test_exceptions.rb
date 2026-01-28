# Test exceptions
print("=== Exceptions ===\n")

print("resque catches error: ")
x = 1
protect
  fail("error")
  x = 2
resque
  x = 3
end
print(x.to_s)
print("\n")

print("no error: ")
y = 1
protect
  y = 2
resque
  y = 3
end
print(y.to_s)
print("\n")
