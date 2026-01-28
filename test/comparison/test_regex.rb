# Test regular expressions
print("=== Regex ===\n")

# Basic match
print("match: ")
s = "hello world"
if s =~ /world/
  print("yes")
else
  print("no")
end if
print("\n")

# No match
print("no match: ")
if s =~ /foo/
  print("yes")
else
  print("no")
end if
print("\n")

# Match position
print("match pos: ")
pos = "abcdef" =~ /cd/
pos.print
print("\n")
