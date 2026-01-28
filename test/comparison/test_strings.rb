# Test string operations
print("=== Strings ===\n")

s = "hello"
print("length: ")
s.length.print
print("\n")

print("toupper: ")
s.toupper.print
print("\n")

print("reverse: ")
s.reverse.print
print("\n")

print("concat: ")
("foo" + "bar").print
print("\n")

print("repeat: ")
("ab" * 3).print
print("\n")

print("index of 'l': ")
s.index("l").print
print("\n")

print("chop: ")
"hello".chop.print
print("\n")

print("split: ")
parts = "a,b,c".split(",")
parts.length.print
print(" parts\n")
