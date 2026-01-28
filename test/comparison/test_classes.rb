# Test classes
print("=== Classes ===\n")

class Point
  def init(x, y)
    @x = x
    @y = y
  end def

  def x
    @x
  end def

  def y
    @y
  end def

  def to_s
    "(" + @x.to_s + "," + @y.to_s + ")"
  end def
end class

p = Point.new
p.init(3, 4)

print("x: ")
p.x.print
print("\n")

print("y: ")
p.y.print
print("\n")

print("to_s: ")
p.to_s.print
print("\n")
