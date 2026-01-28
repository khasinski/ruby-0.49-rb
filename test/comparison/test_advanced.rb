# Test advanced features
print("=== Advanced ===\n")

# Test chained comparisons (Ruby 0.49 returns RHS when true)
print("1 < 2 < 3: ")
r = 1 < 2 < 3
if r
  print("yes")
else
  print("no")
end if
print("\n")

# Test multiple assignment
print("Multiple assign: ")
a, b, c = 1, 2, 3
a.print
print(" ")
b.print
print(" ")
c.print
print("\n")

# Test nested blocks
print("Nested: ")
do 2.times using i
  do 2.times using j
    (i * 2 + j).print
    print(" ")
  end
end
print("\n")

# Test instance variables
class Box
  def set(v)
    @value = v
  end def
  def get
    @value
  end def
end class

b = Box.new
b.set(42)
print("ivar: ")
b.get.print
print("\n")

# Test recursion with closure
def fib(n)
  if n < 2
    n
  else
    fib(n-1) + fib(n-2)
  end if
end def

print("fib(10): ")
fib(10).print
print("\n")
