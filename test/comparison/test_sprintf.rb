# Test sprintf
print("=== Sprintf ===\n")

print("int: ")
sprintf("%d", 42).print
print("\n")

print("padded: ")
sprintf("%05d", 42).print
print("\n")

print("string: ")
sprintf("%s", "hello").print
print("\n")

print("multiple: ")
sprintf("%s is %d", "answer", 42).print
print("\n")

print("hex: ")
sprintf("%x", 255).print
print("\n")
