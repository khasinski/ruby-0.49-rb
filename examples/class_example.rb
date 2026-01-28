# Classes in Ruby 0.49

class Counter
  def init(start)
    @value = start
  end def

  def increment
    @value = @value + 1
  end def

  def decrement
    @value = @value - 1
  end def

  def value
    @value
  end def

  def to_s
    @value.to_s
  end def
end class

# Create a counter
c = Counter.new
c.init(10)

print("Initial: ")
c.value.print
print("\n")

c.increment
c.increment
c.increment

print("After 3 increments: ")
c.value.print
print("\n")

c.decrement

print("After 1 decrement: ")
c.value.print
print("\n")
