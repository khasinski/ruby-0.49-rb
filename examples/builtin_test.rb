# Test built-in methods

# Test is_nil
print("Testing is_nil:\n")
x = nil
print("  nil.is_nil: ")
x.is_nil.print
print("\n")

x = 42
print("  42.is_nil: ")
r = x.is_nil
if r
  print("1")
else
  print("nil")
end if
print("\n")

# Test is_kind_of
print("\nTesting is_kind_of:\n")
a = [1, 2, 3]
print("  [1,2,3].is_kind_of(Array): ")
if a.is_kind_of(Array)
  print("1")
else
  print("nil")
end if
print("\n")

# Test abs
print("\nTesting abs:\n")
n = -5
print("  (-5).abs: ")
n.abs.print
print("\n")

# Test toupper/tolower
print("\nTesting string case:\n")
s = "Hello World"
print("  'Hello World'.toupper: ")
s.toupper.print
print("\n")
print("  'Hello World'.tolower: ")
s.tolower.print
print("\n")

# Test index
print("\nTesting index:\n")
s = "hello"
print("  'hello'.index('l'): ")
s.index("l").print
print("\n")

# Test reverse
print("\nTesting reverse:\n")
s = "ruby"
print("  'ruby'.reverse: ")
s.reverse.print
print("\n")

a = [1, 2, 3]
print("  [1,2,3].reverse: ")
a.reverse.to_s.print
print("\n")

# Test chr
print("\nTesting chr:\n")
n = 65
print("  65.chr: ")
n.chr.print
print("\n")

# Test step
print("\nTesting step:\n")
print("  1.step(10, 2): ")
do 1.step(10, 2) using i
  i.print
  print(" ")
end
print("\n")

print("\nAll tests passed!\n")
