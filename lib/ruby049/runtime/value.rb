# frozen_string_literal: true

module Ruby049
  module Runtime
    # Ruby 0.49's nil value
    # In 0.49, nil was represented as 0 (Qnil)
    class RubyNil
      def self.instance
        @instance ||= new
      end

      def truthy?
        false
      end

      def to_s
        "nil"
      end

      def inspect
        "nil"
      end

      def ruby_class
        @ruby_class ||= nil
      end

      def ruby_class=(klass)
        @ruby_class = klass
      end
    end

    # Base class for Ruby objects
    class RubyObject
      attr_accessor :ruby_class
      attr_reader :instance_variables

      def initialize(ruby_class = nil)
        @ruby_class = ruby_class
        @instance_variables = {}
        @singleton_class = nil
      end

      def truthy?
        true
      end

      def ivar_get(name)
        @instance_variables[name] || RubyNil.instance
      end

      def ivar_set(name, value)
        @instance_variables[name] = value
      end

      def singleton_class
        @singleton_class ||= RubyClass.new(
          name: "#<Class:#{object_id}>",
          superclass: @ruby_class,
          singleton: true
        )
      end

      def to_s
        "#<#{@ruby_class&.name || 'Object'}:0x#{object_id.to_s(16)}>"
      end

      def inspect
        to_s
      end
    end

    # Ruby 0.49 Fixnum (small integer)
    # In 0.49, Fixnums were tagged pointers
    class RubyFixnum
      attr_reader :value
      attr_accessor :ruby_class

      def initialize(value)
        @value = value
      end

      def truthy?
        true
      end

      def to_s
        @value.to_s
      end

      def inspect
        to_s
      end

      def ==(other)
        case other
        when RubyFixnum
          @value == other.value
        when RubyFloat
          @value == other.value
        else
          false
        end
      end

      def hash
        @value.hash
      end

      def eql?(other)
        other.is_a?(RubyFixnum) && @value == other.value
      end
    end

    # Ruby 0.49 Float
    class RubyFloat < RubyObject
      attr_reader :value

      def initialize(value, ruby_class = nil)
        super(ruby_class)
        @value = value
      end

      def truthy?
        true
      end

      def to_s
        @value.to_s
      end

      def inspect
        to_s
      end

      def ==(other)
        case other
        when RubyFloat
          @value == other.value
        when RubyFixnum
          @value == other.value
        else
          false
        end
      end
    end

    # Ruby 0.49 String
    class RubyString < RubyObject
      attr_accessor :value

      def initialize(value = "", ruby_class = nil)
        super(ruby_class)
        @value = value
      end

      # Ruby 0.49: empty string is falsy
      def truthy?
        !@value.empty?
      end

      def to_s
        @value
      end

      def inspect
        @value.inspect
      end

      def length
        @value.length
      end

      def ==(other)
        case other
        when RubyString
          @value == other.value
        else
          false
        end
      end

      def hash
        @value.hash
      end

      def eql?(other)
        other.is_a?(RubyString) && @value == other.value
      end
    end

    # Ruby 0.49 Array
    class RubyArray < RubyObject
      attr_accessor :elements

      def initialize(elements = [], ruby_class = nil)
        super(ruby_class)
        @elements = elements
      end

      def truthy?
        true
      end

      def to_s
        @elements.map { |e| e.respond_to?(:inspect) ? e.inspect : e.to_s }.join(", ")
      end

      def inspect
        "[#{to_s}]"
      end

      def length
        @elements.length
      end

      def [](index)
        case index
        when RubyFixnum
          @elements[index.value] || RubyNil.instance
        when Integer
          @elements[index] || RubyNil.instance
        else
          RubyNil.instance
        end
      end

      def []=(index, value)
        case index
        when RubyFixnum
          @elements[index.value] = value
        when Integer
          @elements[index] = value
        end
        value
      end
    end

    # Ruby 0.49 Dict (Hash) - Note: called "Dict" not "Hash" in 0.49!
    class RubyDict < RubyObject
      attr_reader :table

      def initialize(ruby_class = nil)
        super(ruby_class)
        @table = {}
      end

      def truthy?
        true
      end

      def to_s
        pairs = @table.map { |k, v| "#{k.inspect}=>#{v.inspect}" }
        "{#{pairs.join(', ')}}"
      end

      def inspect
        to_s
      end

      def [](key)
        @table[key] || RubyNil.instance
      end

      def []=(key, value)
        @table[key] = value
      end

      def keys
        @table.keys
      end

      def values
        @table.values
      end
    end

    # Ruby 0.49 Symbol (represented as ID internally)
    # In Ruby 0.49, symbols were integer IDs, and to_s returned the ID number
    class RubySymbol
      attr_reader :name, :id
      attr_accessor :ruby_class

      @@symbols = {}
      @@next_id = 4096  # Start at a realistic base like Ruby 0.49

      def self.intern(name)
        @@symbols[name] ||= new(name)
      end

      def initialize(name)
        @name = name
        # Generate a consistent ID based on the symbol name hash
        # This ensures same symbols get same IDs across runs
        @id = 4096 + (name.hash.abs % 10000) * 8
      end

      def truthy?
        true
      end

      # Ruby 0.49: to_s returns the integer ID as a string
      def to_s
        @id.to_s
      end

      def inspect
        "\\#{@name}"  # Ruby 0.49 used \symbol syntax
      end

      def ==(other)
        equal?(other)
      end

      def hash
        @id
      end

      def eql?(other)
        equal?(other)
      end

      # Get the actual name (for internal use)
      def sym_name
        @name
      end
    end

    # Ruby 0.49 Regexp
    class RubyRegexp < RubyObject
      attr_reader :source, :regexp

      def initialize(source, ruby_class = nil)
        super(ruby_class)
        @source = source
        @regexp = Regexp.new(source)
      end

      def truthy?
        true
      end

      def to_s
        "/#{@source}/"
      end

      def inspect
        to_s
      end

      def match(str)
        case str
        when RubyString
          @regexp.match(str.value)
        when String
          @regexp.match(str)
        end
      end
    end

    # Ruby 0.49 Range
    class RubyRange < RubyObject
      attr_reader :first, :last, :exclusive

      def initialize(first, last, exclusive = false, ruby_class = nil)
        super(ruby_class)
        @first = first
        @last = last
        @exclusive = exclusive
      end

      def truthy?
        true
      end

      def to_s
        op = @exclusive ? "..." : ".."
        "#{@first.inspect}#{op}#{@last.inspect}"
      end

      def inspect
        to_s
      end

      def each
        return enum_for(:each) unless block_given?

        current = @first
        last_val = @last

        # Get numeric values
        first_num = case current
                    when RubyFixnum then current.value
                    when Integer then current
                    end
        last_num = case last_val
                   when RubyFixnum then last_val.value
                   when Integer then last_val
                   end

        if first_num && last_num
          range = @exclusive ? (first_num...last_num) : (first_num..last_num)
          range.each do |n|
            yield RubyFixnum.new(n)
          end
        end

        self
      end
    end

    # Ruby 0.49 Class
    class RubyClass < RubyObject
      attr_reader :name, :superclass, :methods, :constants, :singleton
      attr_accessor :ruby_class  # Metaclass

      def initialize(name:, superclass: nil, singleton: false)
        @name = name
        @superclass = superclass
        @methods = {}
        @constants = {}
        @singleton = singleton
        @instance_variables = {}
      end

      def truthy?
        true
      end

      def define_method(name, method)
        @methods[name] = method
      end

      def lookup_method(name)
        @methods[name] || @superclass&.lookup_method(name)
      end

      def define_constant(name, value)
        @constants[name] = value
      end

      def lookup_constant(name)
        @constants[name] || @superclass&.lookup_constant(name)
      end

      def to_s
        @name || "#<Class:0x#{object_id.to_s(16)}>"
      end

      def inspect
        to_s
      end

      def new(*args)
        obj = RubyObject.new(self)
        init_method = lookup_method("init")
        if init_method
          # Call initializer
        end
        obj
      end
    end

    # Ruby 0.49 Module
    class RubyModule < RubyObject
      attr_reader :name, :methods, :constants

      def initialize(name:)
        super(nil)
        @name = name
        @methods = {}
        @constants = {}
      end

      def truthy?
        true
      end

      def define_method(name, method)
        @methods[name] = method
      end

      def lookup_method(name)
        @methods[name]
      end

      def define_constant(name, value)
        @constants[name] = value
      end

      def lookup_constant(name)
        @constants[name]
      end

      def to_s
        @name || "#<Module:0x#{object_id.to_s(16)}>"
      end

      def inspect
        to_s
      end
    end

    # Ruby 0.49 Method object
    class RubyMethod
      attr_reader :name, :params, :body, :owner, :scope

      def initialize(name:, params:, body:, owner:, scope: :method)
        @name = name
        @params = params
        @body = body
        @owner = owner
        @scope = scope  # :method, :func, or :cfunc
      end

      def to_s
        "#<Method: #{@owner&.name || 'Object'}##{@name}>"
      end

      def inspect
        to_s
      end
    end

    # Built-in method (C function equivalent)
    class BuiltinMethod
      attr_reader :name, :arity, :block

      def initialize(name, arity = -1, &block)
        @name = name
        @arity = arity
        @block = block
      end

      def call(receiver, *args, evaluator: nil)
        @block.call(receiver, *args, evaluator: evaluator)
      end
    end
  end
end
