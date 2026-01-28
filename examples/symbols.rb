# Symbols in Ruby 0.49
# Note: Symbols use \ prefix, not :

sym = \hello
print("Symbol: ")
sym.to_s.print
print("\n")

# The :: operator was for keyword-style arguments!
# a :: b was equivalent to [a, b]
# This was used for pseudo-keyword arguments:

def greet(*kws)
  name = kws.assoc(\name)
  greeting = kws.assoc(\greeting)

  if greeting then
    print(greeting[1])
  else
    print("Hello")
  end if

  print(", ")

  if name then
    print(name[1])
  else
    print("World")
  end if

  print("!\n")
end def

greet(\name :: "Ruby", \greeting :: "Greetings")
greet(\name :: "World")
