# Test inheritance
print("=== Inheritance ===\n")

class Animal
  def speak
    "..."
  end def

  def name
    "Animal"
  end def
end class

class Dog : Animal
  def speak
    "Woof!"
  end def
end class

a = Animal.new
d = Dog.new

print("Animal speak: ")
a.speak.print
print("\n")

print("Dog speak: ")
d.speak.print
print("\n")

print("Dog name: ")
d.name.print
print("\n")
