# Test global variables
print("=== Globals ===\n")

$foo = 42
print("$foo: ")
$foo.print
print("\n")

$bar = "hello"
print("$bar: ")
$bar.print
print("\n")

# Test $$ (process id exists)
print("$$ exists: ")
if $$
  print("yes")
else
  print("no")
end if
print("\n")
