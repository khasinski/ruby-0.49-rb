# frozen_string_literal: true

module Ruby049
  module Runtime
    class Runtime
      attr_reader :globals, :classes, :top_self
      attr_accessor :output_record_separator, :input_record_separator
      attr_accessor :last_line, :last_match

      def initialize
        @globals = {}
        @classes = {}
        @constants = {}

        # Initialize special globals
        @output_record_separator = ""  # $\
        @input_record_separator = "\n" # $/
        @last_line = RubyNil.instance  # $_
        @last_match = RubyNil.instance # $~

        setup_builtin_classes
        setup_top_self
        setup_builtin_globals
      end

      def setup_builtin_classes
        # Create class hierarchy (simplified from Ruby 0.49)
        # Object is the root
        @c_object = RubyClass.new(name: "Object", superclass: nil)
        @classes["Object"] = @c_object

        # Module and Class
        @c_module = RubyClass.new(name: "Module", superclass: @c_object)
        @c_class = RubyClass.new(name: "Class", superclass: @c_module)
        @classes["Module"] = @c_module
        @classes["Class"] = @c_class

        # Set metaclasses
        @c_object.ruby_class = @c_class
        @c_module.ruby_class = @c_class
        @c_class.ruby_class = @c_class

        # Nil class
        @c_nil = RubyClass.new(name: "Nil", superclass: @c_object)
        @classes["Nil"] = @c_nil
        RubyNil.instance.ruby_class = @c_nil

        # Fixnum
        @c_fixnum = RubyClass.new(name: "Fixnum", superclass: @c_object)
        @classes["Fixnum"] = @c_fixnum

        # Float
        @c_float = RubyClass.new(name: "Float", superclass: @c_object)
        @classes["Float"] = @c_float

        # String
        @c_string = RubyClass.new(name: "String", superclass: @c_object)
        @classes["String"] = @c_string

        # Array
        @c_array = RubyClass.new(name: "Array", superclass: @c_object)
        @classes["Array"] = @c_array

        # Dict (Hash)
        @c_dict = RubyClass.new(name: "Dict", superclass: @c_object)
        @classes["Dict"] = @c_dict

        # Range
        @c_range = RubyClass.new(name: "Range", superclass: @c_object)
        @classes["Range"] = @c_range

        # Regexp
        @c_regexp = RubyClass.new(name: "Regexp", superclass: @c_object)
        @classes["Regexp"] = @c_regexp

        # Symbol (in 0.49 symbols were IDs/Fixnum, but we give them their own class for method lookup)
        @c_symbol = RubyClass.new(name: "Symbol", superclass: @c_object)
        @classes["Symbol"] = @c_symbol

        # Kernel module (contains built-in methods)
        @m_kernel = RubyModule.new(name: "Kernel")
        @classes["Kernel"] = @m_kernel

        # Comparable module
        @m_comparable = RubyModule.new(name: "Comparable")
        @classes["Comparable"] = @m_comparable

        # Enumerable module
        @m_enumerable = RubyModule.new(name: "Enumerable")
        @classes["Enumerable"] = @m_enumerable

        # Set up constants
        @constants["%Object"] = @c_object
        @constants["%Module"] = @c_module
        @constants["%Class"] = @c_class
        @constants["%Nil"] = @c_nil
        @constants["%Fixnum"] = @c_fixnum
        @constants["%Float"] = @c_float
        @constants["%String"] = @c_string
        @constants["%Array"] = @c_array
        @constants["%Dict"] = @c_dict
        @constants["%Range"] = @c_range
        @constants["%Regexp"] = @c_regexp
        @constants["%Symbol"] = @c_symbol
        @constants["%Kernel"] = @m_kernel
        @constants["%Comparable"] = @m_comparable
        @constants["%Enumerable"] = @m_enumerable

        setup_kernel_methods
        setup_object_methods
        setup_class_methods
        setup_fixnum_methods
        setup_float_methods
        setup_string_methods
        setup_array_methods
        setup_dict_methods
        setup_range_methods
        setup_nil_methods
        setup_comparable_methods
        setup_module_methods
        setup_symbol_methods
      end

      def setup_top_self
        @top_self = RubyObject.new(@c_object)
        # In Ruby 0.49, top-level self was just an Object
      end

      def setup_builtin_globals
        @globals["$*"] = RubyArray.new([], @c_array)  # ARGV
        @globals["$ARGV"] = @globals["$*"]
        @globals["$/"] = RubyString.new("\n", @c_string)
        @globals["$\\"] = RubyString.new("", @c_string)
        @globals["$,"] = RubyNil.instance
        @globals["$."] = RubyFixnum.new(0)
        @globals["$_"] = RubyNil.instance
        @globals["$~"] = RubyNil.instance
        @globals["$="] = RubyNil.instance  # Case insensitive flag
        @globals["$!"] = RubyNil.instance  # Last exception
        @globals["$@"] = RubyNil.instance  # Exception backtrace
        @globals["$$"] = RubyFixnum.new(Process.pid)
        @globals["$?"] = RubyNil.instance  # Last process status
      end

      def setup_kernel_methods
        # print - the workhorse output method
        @m_kernel.define_method("print", BuiltinMethod.new("print", -1) do |recv, *args, evaluator:|
          output = args.map do |arg|
            case arg
            when RubyNil then ""
            when RubyString then arg.value
            else arg.to_s
            end
          end.join

          # Add output record separator
          ors = evaluator&.runtime&.globals&.dig("$\\")
          if ors.is_a?(RubyString)
            output += ors.value
          end

          $stdout.print output
          RubyNil.instance
        end)

        # puts equivalent (using print with newline)
        @m_kernel.define_method("p", BuiltinMethod.new("p", -1) do |recv, *args, evaluator:|
          output = args.map(&:inspect).join("\n")
          puts output
          args.length == 1 ? args.first : RubyArray.new(args)
        end)

        # gets - read a line
        @m_kernel.define_method("gets", BuiltinMethod.new("gets", 0) do |recv, evaluator:|
          line = $stdin.gets
          if line
            result = RubyString.new(line, evaluator&.runtime&.classes&.dig("String"))
            evaluator&.runtime&.globals&.[]=("$_", result)
            result
          else
            RubyNil.instance
          end
        end)

        # exit
        @m_kernel.define_method("exit", BuiltinMethod.new("exit", -1) do |recv, *args, evaluator:|
          status = args.first
          code = status.is_a?(RubyFixnum) ? status.value : 0
          exit(code)
        end)

        # fail (raise exception)
        @m_kernel.define_method("fail", BuiltinMethod.new("fail", -1) do |recv, *args, evaluator:|
          msg = args.first
          msg_str = msg.is_a?(RubyString) ? msg.value : msg.to_s
          raise Ruby049::RuntimeError, msg_str
        end)

        # iterator_p (modern Ruby's block_given?)
        @m_kernel.define_method("iterator_p", BuiltinMethod.new("iterator_p", 0) do |recv, evaluator:|
          evaluator&.block ? true_value : RubyNil.instance
        end)

        # eval
        @m_kernel.define_method("eval", BuiltinMethod.new("eval", 1) do |recv, code, evaluator:|
          code_str = code.is_a?(RubyString) ? code.value : code.to_s
          Ruby049.run(code_str)
        end)

        # load
        @m_kernel.define_method("load", BuiltinMethod.new("load", 1) do |recv, filename, evaluator:|
          path = filename.is_a?(RubyString) ? filename.value : filename.to_s
          Ruby049.run_file(path)
        end)

        # require (simplified)
        @m_kernel.define_method("require", BuiltinMethod.new("require", 1) do |recv, filename, evaluator:|
          # Simplified - just load for now
          path = filename.is_a?(RubyString) ? filename.value : filename.to_s
          Ruby049.run_file(path)
        end)

        # sprintf - format string
        @m_kernel.define_method("sprintf", BuiltinMethod.new("sprintf", -1) do |recv, *args, evaluator:|
          format_str = args.shift
          format = format_str.is_a?(RubyString) ? format_str.value : format_str.to_s

          # Convert Ruby049 values to Ruby values for sprintf
          values = args.map do |arg|
            case arg
            when RubyFixnum then arg.value
            when RubyFloat then arg.value
            when RubyString then arg.value
            when RubyNil then ""
            else arg.to_s
            end
          end

          result = format % values
          RubyString.new(result, evaluator&.runtime&.classes&.dig("String"))
        end)

        # printf - print formatted string
        @m_kernel.define_method("printf", BuiltinMethod.new("printf", -1) do |recv, *args, evaluator:|
          format_str = args.shift
          format = format_str.is_a?(RubyString) ? format_str.value : format_str.to_s

          values = args.map do |arg|
            case arg
            when RubyFixnum then arg.value
            when RubyFloat then arg.value
            when RubyString then arg.value
            when RubyNil then ""
            else arg.to_s
            end
          end

          $stdout.print(format % values)
          RubyNil.instance
        end)

        # format - alias for sprintf
        @m_kernel.define_method("format", @m_kernel.lookup_method("sprintf"))
      end

      def setup_object_methods
        # to_s
        @c_object.define_method("to_s", BuiltinMethod.new("to_s", 0) do |recv, evaluator:|
          RubyString.new(recv.to_s, evaluator&.runtime&.classes&.dig("String"))
        end)

        # to_a (in 0.49, Object#to_a returned [self])
        @c_object.define_method("to_a", BuiltinMethod.new("to_a", 0) do |recv, evaluator:|
          RubyArray.new([recv], evaluator&.runtime&.classes&.dig("Array"))
        end)

        # class
        @c_object.define_method("class", BuiltinMethod.new("class", 0) do |recv, evaluator:|
          recv.ruby_class || evaluator&.runtime&.classes&.dig("Object")
        end)

        # == (default: identity)
        @c_object.define_method("==", BuiltinMethod.new("==", 1) do |recv, other, evaluator:|
          recv.equal?(other) ? true_value : RubyNil.instance
        end)

        # !=
        @c_object.define_method("!=", BuiltinMethod.new("!=", 1) do |recv, other, evaluator:|
          eq_result = call_method(recv, "==", [other], evaluator: evaluator)
          eq_result.truthy? ? RubyNil.instance : true_value
        end)

        # !
        @c_object.define_method("!", BuiltinMethod.new("!", 0) do |recv, evaluator:|
          recv.truthy? ? RubyNil.instance : true_value
        end)

        # responds_to - Ruby 0.49 used responds_to (not respond_to)
        @c_object.define_method("responds_to", BuiltinMethod.new("responds_to", 1) do |recv, method_name, evaluator:|
          name = case method_name
                 when RubyString then method_name.value
                 when RubySymbol then method_name.name
                 when RubyFixnum then evaluator&.runtime&.id_to_name(method_name.value)
                 else method_name.to_s
                 end
          klass = recv.ruby_class || evaluator&.runtime&.classes&.dig("Object")
          klass.lookup_method(name) ? true_value : RubyNil.instance
        end)

        # is_nil - returns false for non-nil objects
        @c_object.define_method("is_nil", BuiltinMethod.new("is_nil", 0) do |recv, evaluator:|
          RubyNil.instance
        end)

        # hash - returns object hash value
        @c_object.define_method("hash", BuiltinMethod.new("hash", 0) do |recv, evaluator:|
          RubyFixnum.new(recv.object_id)
        end)

        # id - returns object ID
        @c_object.define_method("id", BuiltinMethod.new("id", 0) do |recv, evaluator:|
          RubyFixnum.new(recv.object_id)
        end)

        # !~ - not match (inverse of =~)
        @c_object.define_method("!~", BuiltinMethod.new("!~", 1) do |recv, pattern, evaluator:|
          match_result = call_method(recv, "=~", [pattern], evaluator: evaluator)
          match_result.truthy? ? RubyNil.instance : true_value
        end)

        # is_member_of - exact class match (unlike is_kind_of which checks inheritance)
        @c_object.define_method("is_member_of", BuiltinMethod.new("is_member_of", 1) do |recv, klass, evaluator:|
          obj_class = recv.ruby_class || evaluator&.runtime&.classes&.dig("Object")
          (obj_class == klass || obj_class.name == klass.name) ? true_value : RubyNil.instance
        end)

        # clone - create a copy of the object
        @c_object.define_method("clone", BuiltinMethod.new("clone", 0) do |recv, evaluator:|
          # For simple objects, just return a dup
          case recv
          when RubyObject
            new_obj = RubyObject.new(recv.ruby_class)
            recv.instance_variables.each do |name, value|
              new_obj.ivar_set(name, value)
            end
            new_obj
          else
            recv.dup
          end
        end)

        # :: operator - Ruby 0.49's keyword argument syntax
        # a :: b is equivalent to [a, b]
        @c_object.define_method("::", BuiltinMethod.new("::", 1) do |recv, other, evaluator:|
          RubyArray.new([recv, other], evaluator&.runtime&.classes&.dig("Array"))
        end)

        # is_kind_of - check if object is instance of class/module
        @c_object.define_method("is_kind_of", BuiltinMethod.new("is_kind_of", 1) do |recv, klass, evaluator:|
          obj_class = recv.ruby_class || evaluator&.runtime&.classes&.dig("Object")
          # Walk up the inheritance chain
          result = RubyNil.instance
          current = obj_class
          while current
            if current == klass || current.name == klass.name
              result = true_value
              break
            end
            current = current.superclass
          end
          result
        end)

        # _inspect - debugging representation (Ruby 0.49 name)
        @c_object.define_method("_inspect", BuiltinMethod.new("_inspect", 0) do |recv, evaluator:|
          RubyString.new(recv.inspect, evaluator&.runtime&.classes&.dig("String"))
        end)

        # apply - call a method by name
        @c_object.define_method("apply", BuiltinMethod.new("apply", -1) do |recv, *args, evaluator:|
          method_name = args.shift
          name_str = case method_name
                     when RubyString then method_name.value
                     when RubySymbol then method_name.name
                     else method_name.to_s
                     end
          evaluator.send(:call_method, recv, name_str, args)
        end)
      end

      def setup_nil_methods
        @c_nil.define_method("to_s", BuiltinMethod.new("to_s", 0) do |recv, evaluator:|
          RubyString.new("", evaluator&.runtime&.classes&.dig("String"))
        end)

        @c_nil.define_method("to_a", BuiltinMethod.new("to_a", 0) do |recv, evaluator:|
          RubyArray.new([], evaluator&.runtime&.classes&.dig("Array"))
        end)

        @c_nil.define_method("!", BuiltinMethod.new("!", 0) do |recv, evaluator:|
          true_value
        end)

        # is_nil returns true for nil
        @c_nil.define_method("is_nil", BuiltinMethod.new("is_nil", 0) do |recv, evaluator:|
          true_value
        end)

        # Nil cannot be cloned
        @c_nil.define_method("clone", BuiltinMethod.new("clone", 0) do |recv, evaluator:|
          recv
        end)

        # + for nil just returns the other operand
        @c_nil.define_method("+", BuiltinMethod.new("+", 1) do |recv, other, evaluator:|
          other
        end)

        # print - Ruby 0.49 nil.print prints "nil"
        @c_nil.define_method("print", BuiltinMethod.new("print", 0) do |recv, evaluator:|
          $stdout.print "nil"
          ors = evaluator&.runtime&.globals&.dig("$\\")
          $stdout.print ors.value if ors.is_a?(RubyString)
          recv
        end)
      end

      def setup_class_methods
        # Class#new - allocate and initialize an instance
        @c_class.define_method("new", BuiltinMethod.new("new", -1) do |recv, *args, evaluator:|
          # recv is the class itself
          klass = recv.is_a?(RubyClass) ? recv : evaluator&.runtime&.classes&.dig("Object")
          instance = RubyObject.new(klass)

          # Call initialize method if it exists (called 'init' in Ruby 0.49)
          if (init_method = klass.lookup_method("init"))
            if init_method.is_a?(RubyMethod)
              evaluator.send(:call_ruby_method, instance, init_method, args)
            elsif init_method.is_a?(BuiltinMethod)
              init_method.call(instance, *args, evaluator: evaluator)
            end
          end

          instance
        end)

        # Class#name
        @c_class.define_method("name", BuiltinMethod.new("name", 0) do |recv, evaluator:|
          RubyString.new(recv.name, evaluator&.runtime&.classes&.dig("String"))
        end)

        # Class#superclass
        @c_class.define_method("superclass", BuiltinMethod.new("superclass", 0) do |recv, evaluator:|
          recv.superclass || RubyNil.instance
        end)
      end

      def setup_fixnum_methods
        # Arithmetic (excluding % which needs special handling)
        %w[+ - * /].each do |op|
          @c_fixnum.define_method(op, BuiltinMethod.new(op, 1) do |recv, other, evaluator:|
            a = recv.value
            b = case other
                when RubyFixnum then other.value
                when RubyFloat then other.value
                when Integer then other
                when Float then other
                else raise Ruby049::RuntimeError, "#{other.class} can't be coerced into Fixnum"
                end
            result = a.send(op, b)
            if result.is_a?(Float)
              RubyFloat.new(result, evaluator&.runtime&.classes&.dig("Float"))
            else
              RubyFixnum.new(result.to_i)
            end
          end)
        end

        # Modulo - Ruby 0.49 uses C-style truncated modulo (remainder)
        @c_fixnum.define_method("%", BuiltinMethod.new("%", 1) do |recv, other, evaluator:|
          a = recv.value
          b = case other
              when RubyFixnum then other.value
              when RubyFloat then other.value
              when Integer then other
              when Float then other
              else raise Ruby049::RuntimeError, "#{other.class} can't be coerced into Fixnum"
              end
          # Use remainder for C-style truncated modulo
          result = a.remainder(b)
          if result.is_a?(Float)
            RubyFloat.new(result, evaluator&.runtime&.classes&.dig("Float"))
          else
            RubyFixnum.new(result.to_i)
          end
        end)

        # Power
        @c_fixnum.define_method("**", BuiltinMethod.new("**", 1) do |recv, other, evaluator:|
          a = recv.value
          b = case other
              when RubyFixnum then other.value
              when RubyFloat then other.value
              else other
              end
          result = a ** b
          if result.is_a?(Float)
            RubyFloat.new(result, evaluator&.runtime&.classes&.dig("Float"))
          else
            RubyFixnum.new(result.to_i)
          end
        end)

        # Comparison - Ruby 0.49 returns RHS when true (enables a < b < c chaining)
        %w[< <= > >=].each do |op|
          @c_fixnum.define_method(op, BuiltinMethod.new(op, 1) do |recv, other, evaluator:|
            a = recv.value
            b = case other
                when RubyFixnum then other.value
                when RubyFloat then other.value
                else other
                end
            result = a.send(op, b)
            # Return OTHER when true (Ruby 0.49 behavior), nil when false
            result ? other : RubyNil.instance
          end)
        end

        # Spaceship operator returns -1, 0, or 1
        @c_fixnum.define_method("<=>", BuiltinMethod.new("<=>", 1) do |recv, other, evaluator:|
          a = recv.value
          b = case other
              when RubyFixnum then other.value
              when RubyFloat then other.value
              else other
              end
          RubyFixnum.new(a <=> b)
        end)

        # Equality
        @c_fixnum.define_method("==", BuiltinMethod.new("==", 1) do |recv, other, evaluator:|
          a = recv.value
          b = case other
              when RubyFixnum then other.value
              when RubyFloat then other.value
              else return RubyNil.instance
              end
          a == b ? true_value : RubyNil.instance
        end)

        # Bitwise
        %w[& | ^ << >>].each do |op|
          @c_fixnum.define_method(op, BuiltinMethod.new(op, 1) do |recv, other, evaluator:|
            a = recv.value
            b = case other
                when RubyFixnum then other.value
                else other.to_i
                end
            RubyFixnum.new(a.send(op, b))
          end)
        end

        # Unary
        @c_fixnum.define_method("-@", BuiltinMethod.new("-@", 0) do |recv, evaluator:|
          RubyFixnum.new(-recv.value)
        end)

        @c_fixnum.define_method("+@", BuiltinMethod.new("+@", 0) do |recv, evaluator:|
          recv
        end)

        @c_fixnum.define_method("~", BuiltinMethod.new("~", 0) do |recv, evaluator:|
          RubyFixnum.new(~recv.value)
        end)

        # to_s
        @c_fixnum.define_method("to_s", BuiltinMethod.new("to_s", 0) do |recv, evaluator:|
          RubyString.new(recv.value.to_s, evaluator&.runtime&.classes&.dig("String"))
        end)

        # print (Ruby 0.49 had print method on objects)
        @c_fixnum.define_method("print", BuiltinMethod.new("print", 0) do |recv, evaluator:|
          output = recv.value.to_s
          ors = evaluator&.runtime&.globals&.dig("$\\")
          output += ors.value if ors.is_a?(RubyString)
          $stdout.print output
          RubyNil.instance
        end)

        # to_i
        @c_fixnum.define_method("to_i", BuiltinMethod.new("to_i", 0) do |recv, evaluator:|
          recv
        end)

        # to_f
        @c_fixnum.define_method("to_f", BuiltinMethod.new("to_f", 0) do |recv, evaluator:|
          RubyFloat.new(recv.value.to_f, evaluator&.runtime&.classes&.dig("Float"))
        end)

        # times
        @c_fixnum.define_method("times", BuiltinMethod.new("times", 0) do |recv, evaluator:|
          recv.value.times do |i|
            evaluator.yield_to_block(RubyFixnum.new(i))
          end
          recv
        end)

        # upto
        @c_fixnum.define_method("upto", BuiltinMethod.new("upto", 1) do |recv, limit, evaluator:|
          max = limit.is_a?(RubyFixnum) ? limit.value : limit.to_i
          (recv.value..max).each do |i|
            evaluator.yield_to_block(RubyFixnum.new(i))
          end
          recv
        end)

        # downto
        @c_fixnum.define_method("downto", BuiltinMethod.new("downto", 1) do |recv, limit, evaluator:|
          min = limit.is_a?(RubyFixnum) ? limit.value : limit.to_i
          recv.value.downto(min) do |i|
            evaluator.yield_to_block(RubyFixnum.new(i))
          end
          recv
        end)

        # Range creation (..)
        @c_fixnum.define_method("..", BuiltinMethod.new("..", 1) do |recv, other, evaluator:|
          RubyRange.new(recv, other, false, evaluator&.runtime&.classes&.dig("Range"))
        end)

        # abs - Ruby 0.49 has a bug: returns (value << 1) | 1 (tagged pointer) instead of abs
        # Original C code checked `if (fix < 0)` on VALUE instead of int, and returned fix not i
        @c_fixnum.define_method("abs", BuiltinMethod.new("abs", 0) do |recv, evaluator:|
          RubyFixnum.new((recv.value << 1) | 1)
        end)

        # chr - convert to character
        @c_fixnum.define_method("chr", BuiltinMethod.new("chr", 0) do |recv, evaluator:|
          RubyString.new(recv.value.chr, evaluator&.runtime&.classes&.dig("String"))
        end)

        # is_integer - returns true for integers
        @c_fixnum.define_method("is_integer", BuiltinMethod.new("is_integer", 0) do |recv, evaluator:|
          true_value
        end)

        # [] - bit access
        @c_fixnum.define_method("[]", BuiltinMethod.new("[]", 1) do |recv, index, evaluator:|
          idx = index.is_a?(RubyFixnum) ? index.value : index.to_i
          RubyFixnum.new((recv.value >> idx) & 1)
        end)

        # step
        @c_fixnum.define_method("step", BuiltinMethod.new("step", 2) do |recv, limit, step, evaluator:|
          max = limit.is_a?(RubyFixnum) ? limit.value : limit.to_i
          inc = step.is_a?(RubyFixnum) ? step.value : step.to_i
          i = recv.value
          if inc > 0
            while i <= max
              evaluator.yield_to_block(RubyFixnum.new(i))
              i += inc
            end
          else
            while i >= max
              evaluator.yield_to_block(RubyFixnum.new(i))
              i += inc
            end
          end
          recv
        end)

        # clone
        @c_fixnum.define_method("clone", BuiltinMethod.new("clone", 0) do |recv, evaluator:|
          recv
        end)
      end

      def setup_float_methods
        # Similar to Fixnum but for floats (excluding % which needs special handling)
        %w[+ - * / **].each do |op|
          @c_float.define_method(op, BuiltinMethod.new(op, 1) do |recv, other, evaluator:|
            a = recv.value
            b = case other
                when RubyFloat then other.value
                when RubyFixnum then other.value
                else other.to_f
                end
            RubyFloat.new(a.send(op, b), evaluator&.runtime&.classes&.dig("Float"))
          end)
        end

        # Modulo - Ruby 0.49 uses C-style truncated modulo
        @c_float.define_method("%", BuiltinMethod.new("%", 1) do |recv, other, evaluator:|
          a = recv.value
          b = case other
              when RubyFloat then other.value
              when RubyFixnum then other.value
              else other.to_f
              end
          RubyFloat.new(a.remainder(b), evaluator&.runtime&.classes&.dig("Float"))
        end)

        # Comparison - Ruby 0.49 returns RHS when true
        %w[< <= > >=].each do |op|
          @c_float.define_method(op, BuiltinMethod.new(op, 1) do |recv, other, evaluator:|
            a = recv.value
            b = case other
                when RubyFloat then other.value
                when RubyFixnum then other.value
                else other.to_f
                end
            result = a.send(op, b)
            result ? other : RubyNil.instance
          end)
        end

        # Spaceship and equality
        %w[<=> ==].each do |op|
          @c_float.define_method(op, BuiltinMethod.new(op, 1) do |recv, other, evaluator:|
            a = recv.value
            b = case other
                when RubyFloat then other.value
                when RubyFixnum then other.value
                else other.to_f
                end
            result = a.send(op, b)
            case result
            when true then true_value
            when false then RubyNil.instance
            when Integer then RubyFixnum.new(result)
            else result
            end
          end)
        end

        @c_float.define_method("to_s", BuiltinMethod.new("to_s", 0) do |recv, evaluator:|
          RubyString.new(recv.value.to_s, evaluator&.runtime&.classes&.dig("String"))
        end)

        @c_float.define_method("to_i", BuiltinMethod.new("to_i", 0) do |recv, evaluator:|
          RubyFixnum.new(recv.value.to_i)
        end)

        @c_float.define_method("to_f", BuiltinMethod.new("to_f", 0) do |recv, evaluator:|
          recv
        end)

        # abs
        @c_float.define_method("abs", BuiltinMethod.new("abs", 0) do |recv, evaluator:|
          RubyFloat.new(recv.value.abs, evaluator&.runtime&.classes&.dig("Float"))
        end)

        # hash
        @c_float.define_method("hash", BuiltinMethod.new("hash", 0) do |recv, evaluator:|
          RubyFixnum.new(recv.value.hash)
        end)

        # is_integer - returns false for floats
        @c_float.define_method("is_integer", BuiltinMethod.new("is_integer", 0) do |recv, evaluator:|
          RubyNil.instance
        end)

        # clone
        @c_float.define_method("clone", BuiltinMethod.new("clone", 0) do |recv, evaluator:|
          RubyFloat.new(recv.value, evaluator&.runtime&.classes&.dig("Float"))
        end)

        # -@ (unary minus)
        @c_float.define_method("-@", BuiltinMethod.new("-@", 0) do |recv, evaluator:|
          RubyFloat.new(-recv.value, evaluator&.runtime&.classes&.dig("Float"))
        end)
      end

      def setup_string_methods
        # Concatenation
        @c_string.define_method("+", BuiltinMethod.new("+", 1) do |recv, other, evaluator:|
          other_str = other.is_a?(RubyString) ? other.value : other.to_s
          RubyString.new(recv.value + other_str, evaluator&.runtime&.classes&.dig("String"))
        end)

        # Repetition
        @c_string.define_method("*", BuiltinMethod.new("*", 1) do |recv, times, evaluator:|
          n = times.is_a?(RubyFixnum) ? times.value : times.to_i
          RubyString.new(recv.value * n, evaluator&.runtime&.classes&.dig("String"))
        end)

        # Comparison
        @c_string.define_method("<=>", BuiltinMethod.new("<=>", 1) do |recv, other, evaluator:|
          other_str = other.is_a?(RubyString) ? other.value : other.to_s
          RubyFixnum.new(recv.value <=> other_str)
        end)

        @c_string.define_method("==", BuiltinMethod.new("==", 1) do |recv, other, evaluator:|
          other_str = other.is_a?(RubyString) ? other.value : nil
          other_str && recv.value == other_str ? true_value : RubyNil.instance
        end)

        # Indexing
        @c_string.define_method("[]", BuiltinMethod.new("[]", -1) do |recv, *args, evaluator:|
          if args.length == 1
            idx = args[0]
            case idx
            when RubyFixnum
              char = recv.value[idx.value]
              char ? RubyFixnum.new(char.ord) : RubyNil.instance
            when RubyRange
              first = idx.first.is_a?(RubyFixnum) ? idx.first.value : idx.first
              last = idx.last.is_a?(RubyFixnum) ? idx.last.value : idx.last
              RubyString.new(recv.value[first..last] || "", evaluator&.runtime&.classes&.dig("String"))
            else
              RubyNil.instance
            end
          elsif args.length == 2
            start = args[0].is_a?(RubyFixnum) ? args[0].value : args[0].to_i
            len = args[1].is_a?(RubyFixnum) ? args[1].value : args[1].to_i
            RubyString.new(recv.value[start, len] || "", evaluator&.runtime&.classes&.dig("String"))
          else
            RubyNil.instance
          end
        end)

        # length
        @c_string.define_method("length", BuiltinMethod.new("length", 0) do |recv, evaluator:|
          RubyFixnum.new(recv.value.length)
        end)

        # concat (<<)
        @c_string.define_method("<<", BuiltinMethod.new("<<", 1) do |recv, other, evaluator:|
          other_str = other.is_a?(RubyString) ? other.value : other.to_s
          recv.value << other_str
          recv
        end)

        # split
        @c_string.define_method("split", BuiltinMethod.new("split", -1) do |recv, *args, evaluator:|
          sep = args.first
          sep_str = sep.is_a?(RubyString) ? sep.value : (sep&.to_s || " ")
          parts = recv.value.split(sep_str)
          elements = parts.map { |s| RubyString.new(s, evaluator&.runtime&.classes&.dig("String")) }
          RubyArray.new(elements, evaluator&.runtime&.classes&.dig("Array"))
        end)

        # chop (remove last char)
        @c_string.define_method("chop", BuiltinMethod.new("chop", 0) do |recv, evaluator:|
          RubyString.new(recv.value.chop, evaluator&.runtime&.classes&.dig("String"))
        end)

        # chomp
        @c_string.define_method("chomp", BuiltinMethod.new("chomp", 0) do |recv, evaluator:|
          RubyString.new(recv.value.chomp, evaluator&.runtime&.classes&.dig("String"))
        end)

        # print (Ruby 0.49 had String#print!)
        @c_string.define_method("print", BuiltinMethod.new("print", 0) do |recv, evaluator:|
          output = recv.value
          ors = evaluator&.runtime&.globals&.dig("$\\")
          output += ors.value if ors.is_a?(RubyString)
          $stdout.print output
          RubyNil.instance
        end)

        # to_i
        @c_string.define_method("to_i", BuiltinMethod.new("to_i", 0) do |recv, evaluator:|
          RubyFixnum.new(recv.value.to_i)
        end)

        # to_f
        @c_string.define_method("to_f", BuiltinMethod.new("to_f", 0) do |recv, evaluator:|
          RubyFloat.new(recv.value.to_f, evaluator&.runtime&.classes&.dig("Float"))
        end)

        # to_s
        @c_string.define_method("to_s", BuiltinMethod.new("to_s", 0) do |recv, evaluator:|
          recv
        end)

        # intern (create symbol)
        @c_string.define_method("intern", BuiltinMethod.new("intern", 0) do |recv, evaluator:|
          RubySymbol.intern(recv.value)
        end)

        # match (=~)
        @c_string.define_method("=~", BuiltinMethod.new("=~", 1) do |recv, pattern, evaluator:|
          regexp = case pattern
                   when RubyRegexp then pattern.regexp
                   when RubyString then Regexp.new(pattern.value)
                   else return RubyNil.instance
                   end
          match = regexp.match(recv.value)
          if match
            evaluator&.runtime&.globals&.[]=("$~", RubyString.new(match[0]))
            RubyFixnum.new(match.begin(0))
          else
            RubyNil.instance
          end
        end)

        # next (succ in modern Ruby, but 0.49 called it "next")
        @c_string.define_method("next", BuiltinMethod.new("next", 0) do |recv, evaluator:|
          RubyString.new(recv.value.succ, evaluator&.runtime&.classes&.dig("String"))
        end)

        # each (iterate lines)
        @c_string.define_method("each", BuiltinMethod.new("each", 0) do |recv, evaluator:|
          recv.value.each_line do |line|
            evaluator.yield_to_block(RubyString.new(line, evaluator&.runtime&.classes&.dig("String")))
          end
          recv
        end)

        # each_byte
        @c_string.define_method("each_byte", BuiltinMethod.new("each_byte", 0) do |recv, evaluator:|
          recv.value.each_byte do |byte|
            evaluator.yield_to_block(RubyFixnum.new(byte))
          end
          recv
        end)

        # toupper - modifies string in place (Ruby 0.49 behavior)
        @c_string.define_method("toupper", BuiltinMethod.new("toupper", 0) do |recv, evaluator:|
          recv.value.upcase!
          recv
        end)

        # tolower - modifies string in place (Ruby 0.49 behavior)
        @c_string.define_method("tolower", BuiltinMethod.new("tolower", 0) do |recv, evaluator:|
          recv.value.downcase!
          recv
        end)

        # ucfirst - capitalize first character, modifies in place (Ruby 0.49 behavior)
        @c_string.define_method("ucfirst", BuiltinMethod.new("ucfirst", 0) do |recv, evaluator:|
          recv.value[0] = recv.value[0].upcase unless recv.value.empty?
          recv
        end)

        # lcfirst - lowercase first character, modifies in place (Ruby 0.49 behavior)
        @c_string.define_method("lcfirst", BuiltinMethod.new("lcfirst", 0) do |recv, evaluator:|
          recv.value[0] = recv.value[0].downcase unless recv.value.empty?
          recv
        end)

        # hex - convert hex string to number
        @c_string.define_method("hex", BuiltinMethod.new("hex", 0) do |recv, evaluator:|
          RubyFixnum.new(recv.value.hex)
        end)

        # oct - convert octal string to number
        @c_string.define_method("oct", BuiltinMethod.new("oct", 0) do |recv, evaluator:|
          RubyFixnum.new(recv.value.oct)
        end)

        # reverse
        @c_string.define_method("reverse", BuiltinMethod.new("reverse", 0) do |recv, evaluator:|
          RubyString.new(recv.value.reverse, evaluator&.runtime&.classes&.dig("String"))
        end)

        # strip
        @c_string.define_method("strip", BuiltinMethod.new("strip", 0) do |recv, evaluator:|
          RubyString.new(recv.value.strip, evaluator&.runtime&.classes&.dig("String"))
        end)

        # index
        @c_string.define_method("index", BuiltinMethod.new("index", -1) do |recv, *args, evaluator:|
          pattern = args[0]
          offset = args[1]
          start = offset.is_a?(RubyFixnum) ? offset.value : 0
          search = case pattern
                   when RubyString then pattern.value
                   when RubyRegexp then pattern.regexp
                   else pattern.to_s
                   end
          idx = recv.value.index(search, start)
          idx ? RubyFixnum.new(idx) : RubyNil.instance
        end)

        # rindex
        @c_string.define_method("rindex", BuiltinMethod.new("rindex", -1) do |recv, *args, evaluator:|
          pattern = args[0]
          offset = args[1]
          start = offset.is_a?(RubyFixnum) ? offset.value : recv.value.length
          search = case pattern
                   when RubyString then pattern.value
                   when RubyRegexp then pattern.regexp
                   else pattern.to_s
                   end
          idx = recv.value.rindex(search, start)
          idx ? RubyFixnum.new(idx) : RubyNil.instance
        end)

        # hash
        @c_string.define_method("hash", BuiltinMethod.new("hash", 0) do |recv, evaluator:|
          RubyFixnum.new(recv.value.hash)
        end)

        # ~ (match against $_)
        @c_string.define_method("~", BuiltinMethod.new("~", 0) do |recv, evaluator:|
          last_line = evaluator&.runtime&.globals&.dig("$_")
          if last_line.is_a?(RubyString)
            call_method(last_line, "=~", [recv], evaluator: evaluator)
          else
            RubyNil.instance
          end
        end)

        # .. (range creation)
        @c_string.define_method("..", BuiltinMethod.new("..", 1) do |recv, other, evaluator:|
          RubyRange.new(recv, other, false, evaluator&.runtime&.classes&.dig("Range"))
        end)

        # clone
        @c_string.define_method("clone", BuiltinMethod.new("clone", 0) do |recv, evaluator:|
          RubyString.new(recv.value.dup, evaluator&.runtime&.classes&.dig("String"))
        end)

        # sub
        @c_string.define_method("sub", BuiltinMethod.new("sub", 2) do |recv, pattern, replacement, evaluator:|
          pat = case pattern
                when RubyString then pattern.value
                when RubyRegexp then pattern.regexp
                else pattern.to_s
                end
          rep = replacement.is_a?(RubyString) ? replacement.value : replacement.to_s
          RubyString.new(recv.value.sub(pat, rep), evaluator&.runtime&.classes&.dig("String"))
        end)

        # gsub
        @c_string.define_method("gsub", BuiltinMethod.new("gsub", 2) do |recv, pattern, replacement, evaluator:|
          pat = case pattern
                when RubyString then pattern.value
                when RubyRegexp then pattern.regexp
                else pattern.to_s
                end
          rep = replacement.is_a?(RubyString) ? replacement.value : replacement.to_s
          RubyString.new(recv.value.gsub(pat, rep), evaluator&.runtime&.classes&.dig("String"))
        end)

        # concat (alias for <<)
        @c_string.define_method("concat", BuiltinMethod.new("concat", 1) do |recv, other, evaluator:|
          other_str = other.is_a?(RubyString) ? other.value : other.to_s
          recv.value << other_str
          recv
        end)

        # []=
        @c_string.define_method("[]=", BuiltinMethod.new("[]=", -1) do |recv, *args, evaluator:|
          if args.length == 2
            idx = args[0]
            val = args[1]
            if idx.is_a?(RubyFixnum)
              # Replace single character
              char = val.is_a?(RubyString) ? val.value : val.to_s
              recv.value[idx.value] = char
            elsif idx.is_a?(RubyRange)
              first = idx.first.is_a?(RubyFixnum) ? idx.first.value : idx.first
              last = idx.last.is_a?(RubyFixnum) ? idx.last.value : idx.last
              replacement = val.is_a?(RubyString) ? val.value : val.to_s
              recv.value[first..last] = replacement
            end
          elsif args.length == 3
            start = args[0].is_a?(RubyFixnum) ? args[0].value : args[0].to_i
            len = args[1].is_a?(RubyFixnum) ? args[1].value : args[1].to_i
            val = args[2].is_a?(RubyString) ? args[2].value : args[2].to_s
            recv.value[start, len] = val
          end
          args.last
        end)
      end

      def setup_array_methods
        # []
        @c_array.define_method("[]", BuiltinMethod.new("[]", 1) do |recv, index, evaluator:|
          recv[index]
        end)

        # []=
        @c_array.define_method("[]=", BuiltinMethod.new("[]=", 2) do |recv, index, value, evaluator:|
          recv[index] = value
        end)

        # length
        @c_array.define_method("length", BuiltinMethod.new("length", 0) do |recv, evaluator:|
          RubyFixnum.new(recv.length)
        end)

        # push
        @c_array.define_method("push", BuiltinMethod.new("push", 1) do |recv, item, evaluator:|
          recv.elements << item
          recv
        end)

        # pop
        @c_array.define_method("pop", BuiltinMethod.new("pop", 0) do |recv, evaluator:|
          recv.elements.pop || RubyNil.instance
        end)

        # shift
        @c_array.define_method("shift", BuiltinMethod.new("shift", 0) do |recv, evaluator:|
          recv.elements.shift || RubyNil.instance
        end)

        # unshift
        @c_array.define_method("unshift", BuiltinMethod.new("unshift", 1) do |recv, item, evaluator:|
          recv.elements.unshift(item)
          recv
        end)

        # first
        @c_array.define_method("first", BuiltinMethod.new("first", 0) do |recv, evaluator:|
          recv.elements.first || RubyNil.instance
        end)

        # last
        @c_array.define_method("last", BuiltinMethod.new("last", 0) do |recv, evaluator:|
          recv.elements.last || RubyNil.instance
        end)

        # each
        @c_array.define_method("each", BuiltinMethod.new("each", 0) do |recv, evaluator:|
          recv.elements.each do |elem|
            evaluator.yield_to_block(elem)
          end
          recv
        end)

        # join
        @c_array.define_method("join", BuiltinMethod.new("join", -1) do |recv, *args, evaluator:|
          sep = args.first
          sep_str = sep.is_a?(RubyString) ? sep.value : (sep&.to_s || "")
          result = recv.elements.map do |e|
            e.is_a?(RubyString) ? e.value : e.to_s
          end.join(sep_str)
          RubyString.new(result, evaluator&.runtime&.classes&.dig("String"))
        end)

        # +
        @c_array.define_method("+", BuiltinMethod.new("+", 1) do |recv, other, evaluator:|
          other_elems = other.is_a?(RubyArray) ? other.elements : [other]
          RubyArray.new(recv.elements + other_elems, evaluator&.runtime&.classes&.dig("Array"))
        end)

        # include (called `is_member` in some 0.49 versions)
        @c_array.define_method("include", BuiltinMethod.new("include", 1) do |recv, item, evaluator:|
          recv.elements.any? { |e| e == item || (e.respond_to?(:value) && item.respond_to?(:value) && e.value == item.value) } ? true_value : RubyNil.instance
        end)

        # assoc (for keyword arg style [[key, val], ...])
        @c_array.define_method("assoc", BuiltinMethod.new("assoc", 1) do |recv, key, evaluator:|
          result = RubyNil.instance
          recv.elements.each do |pair|
            next unless pair.is_a?(RubyArray) && pair.elements.length >= 1
            first = pair.elements[0]
            if first == key || (first.respond_to?(:value) && key.respond_to?(:value) && first.value == key.value)
              result = pair
              break
            end
          end
          result
        end)

        # to_s
        @c_array.define_method("to_s", BuiltinMethod.new("to_s", 0) do |recv, evaluator:|
          RubyString.new(recv.inspect, evaluator&.runtime&.classes&.dig("String"))
        end)

        # << (append)
        @c_array.define_method("<<", BuiltinMethod.new("<<", 1) do |recv, item, evaluator:|
          recv.elements << item
          recv
        end)

        # * (times - join with separator or repeat)
        @c_array.define_method("*", BuiltinMethod.new("*", 1) do |recv, arg, evaluator:|
          if arg.is_a?(RubyString)
            # Join with separator
            result = recv.elements.map { |e| e.is_a?(RubyString) ? e.value : e.to_s }.join(arg.value)
            RubyString.new(result, evaluator&.runtime&.classes&.dig("String"))
          elsif arg.is_a?(RubyFixnum)
            # Repeat array
            RubyArray.new(recv.elements * arg.value, evaluator&.runtime&.classes&.dig("Array"))
          else
            recv
          end
        end)

        # clone
        @c_array.define_method("clone", BuiltinMethod.new("clone", 0) do |recv, evaluator:|
          RubyArray.new(recv.elements.dup, evaluator&.runtime&.classes&.dig("Array"))
        end)

        # reverse
        @c_array.define_method("reverse", BuiltinMethod.new("reverse", 0) do |recv, evaluator:|
          RubyArray.new(recv.elements.reverse, evaluator&.runtime&.classes&.dig("Array"))
        end)

        # sort
        @c_array.define_method("sort", BuiltinMethod.new("sort", 0) do |recv, evaluator:|
          sorted = recv.elements.sort do |a, b|
            result = call_method(a, "<=>", [b], evaluator: evaluator)
            result.is_a?(RubyFixnum) ? result.value : 0
          end
          RubyArray.new(sorted, evaluator&.runtime&.classes&.dig("Array"))
        end)

        # delete - remove element by value
        @c_array.define_method("delete", BuiltinMethod.new("delete", 1) do |recv, item, evaluator:|
          deleted = nil
          recv.elements.delete_if do |e|
            if e == item || (e.respond_to?(:value) && item.respond_to?(:value) && e.value == item.value)
              deleted = e
              true
            else
              false
            end
          end
          deleted || RubyNil.instance
        end)

        # delete_if - remove elements matching block
        @c_array.define_method("delete_if", BuiltinMethod.new("delete_if", 0) do |recv, evaluator:|
          recv.elements.delete_if do |elem|
            result = evaluator.yield_to_block(elem)
            result.truthy?
          end
          recv
        end)

        # clear
        @c_array.define_method("clear", BuiltinMethod.new("clear", 0) do |recv, evaluator:|
          recv.elements.clear
          recv
        end)

        # fill
        @c_array.define_method("fill", BuiltinMethod.new("fill", -1) do |recv, *args, evaluator:|
          if args.length == 1
            # fill(value) - fill entire array
            value = args[0]
            (0...recv.elements.length).each { |i| recv.elements[i] = value }
          elsif args.length == 2
            # fill(value, start) or fill(value, range)
            value = args[0]
            if args[1].is_a?(RubyRange)
              range = args[1]
              first = range.first.is_a?(RubyFixnum) ? range.first.value : range.first
              last = range.last.is_a?(RubyFixnum) ? range.last.value : range.last
              (first..last).each { |i| recv.elements[i] = value if i < recv.elements.length }
            else
              start = args[1].is_a?(RubyFixnum) ? args[1].value : args[1].to_i
              (start...recv.elements.length).each { |i| recv.elements[i] = value }
            end
          elsif args.length == 3
            # fill(value, start, length)
            value = args[0]
            start = args[1].is_a?(RubyFixnum) ? args[1].value : args[1].to_i
            len = args[2].is_a?(RubyFixnum) ? args[2].value : args[2].to_i
            (start...(start + len)).each { |i| recv.elements[i] = value if i < recv.elements.length }
          end
          recv
        end)

        # rassoc - reverse assoc (search by second element)
        @c_array.define_method("rassoc", BuiltinMethod.new("rassoc", 1) do |recv, key, evaluator:|
          result = RubyNil.instance
          recv.elements.each do |pair|
            next unless pair.is_a?(RubyArray) && pair.elements.length >= 2
            second = pair.elements[1]
            if second == key || (second.respond_to?(:value) && key.respond_to?(:value) && second.value == key.value)
              result = pair
              break
            end
          end
          result
        end)

        # to_a
        @c_array.define_method("to_a", BuiltinMethod.new("to_a", 0) do |recv, evaluator:|
          recv
        end)

        # _inspect
        @c_array.define_method("_inspect", BuiltinMethod.new("_inspect", 0) do |recv, evaluator:|
          RubyString.new(recv.inspect, evaluator&.runtime&.classes&.dig("String"))
        end)
      end

      def setup_dict_methods
        # []
        @c_dict.define_method("[]", BuiltinMethod.new("[]", 1) do |recv, key, evaluator:|
          recv[key]
        end)

        # []=
        @c_dict.define_method("[]=", BuiltinMethod.new("[]=", 2) do |recv, key, value, evaluator:|
          recv[key] = value
        end)

        # keys
        @c_dict.define_method("keys", BuiltinMethod.new("keys", 0) do |recv, evaluator:|
          RubyArray.new(recv.keys, evaluator&.runtime&.classes&.dig("Array"))
        end)

        # values
        @c_dict.define_method("values", BuiltinMethod.new("values", 0) do |recv, evaluator:|
          RubyArray.new(recv.values, evaluator&.runtime&.classes&.dig("Array"))
        end)

        # each
        @c_dict.define_method("each", BuiltinMethod.new("each", 0) do |recv, evaluator:|
          recv.table.each do |k, v|
            pair = RubyArray.new([k, v], evaluator&.runtime&.classes&.dig("Array"))
            evaluator.yield_to_block(pair)
          end
          recv
        end)

        # to_s
        @c_dict.define_method("to_s", BuiltinMethod.new("to_s", 0) do |recv, evaluator:|
          RubyString.new(recv.inspect, evaluator&.runtime&.classes&.dig("String"))
        end)

        # length
        @c_dict.define_method("length", BuiltinMethod.new("length", 0) do |recv, evaluator:|
          RubyFixnum.new(recv.table.length)
        end)

        # each_key
        @c_dict.define_method("each_key", BuiltinMethod.new("each_key", 0) do |recv, evaluator:|
          recv.table.each_key do |k|
            evaluator.yield_to_block(k)
          end
          recv
        end)

        # each_value (alias for each in 0.49)
        @c_dict.define_method("each_value", BuiltinMethod.new("each_value", 0) do |recv, evaluator:|
          recv.table.each_value do |v|
            evaluator.yield_to_block(v)
          end
          recv
        end)

        # each_pair
        @c_dict.define_method("each_pair", BuiltinMethod.new("each_pair", 0) do |recv, evaluator:|
          recv.table.each do |k, v|
            pair = RubyArray.new([k, v], evaluator&.runtime&.classes&.dig("Array"))
            evaluator.yield_to_block(pair)
          end
          recv
        end)

        # delete
        @c_dict.define_method("delete", BuiltinMethod.new("delete", 1) do |recv, key, evaluator:|
          deleted = recv[key]
          # Find and remove the key
          recv.table.delete_if do |k, _v|
            k == key || (k.respond_to?(:value) && key.respond_to?(:value) && k.value == key.value)
          end
          deleted
        end)

        # delete_if
        @c_dict.define_method("delete_if", BuiltinMethod.new("delete_if", 0) do |recv, evaluator:|
          recv.table.delete_if do |k, v|
            pair = RubyArray.new([k, v], evaluator&.runtime&.classes&.dig("Array"))
            result = evaluator.yield_to_block(pair)
            result.truthy?
          end
          recv
        end)

        # clear
        @c_dict.define_method("clear", BuiltinMethod.new("clear", 0) do |recv, evaluator:|
          recv.table.clear
          recv
        end)

        # includes / has_key
        @c_dict.define_method("includes", BuiltinMethod.new("includes", 1) do |recv, key, evaluator:|
          recv.table.any? do |k, _v|
            k == key || (k.respond_to?(:value) && key.respond_to?(:value) && k.value == key.value)
          end ? true_value : RubyNil.instance
        end)
        @c_dict.define_method("has_key", @c_dict.lookup_method("includes"))

        # has_value
        @c_dict.define_method("has_value", BuiltinMethod.new("has_value", 1) do |recv, val, evaluator:|
          recv.table.any? do |_k, v|
            v == val || (v.respond_to?(:value) && val.respond_to?(:value) && v.value == val.value)
          end ? true_value : RubyNil.instance
        end)

        # clone
        @c_dict.define_method("clone", BuiltinMethod.new("clone", 0) do |recv, evaluator:|
          new_dict = RubyDict.new(evaluator&.runtime&.classes&.dig("Dict"))
          recv.table.each do |k, v|
            new_dict[k] = v
          end
          new_dict
        end)

        # to_a
        @c_dict.define_method("to_a", BuiltinMethod.new("to_a", 0) do |recv, evaluator:|
          pairs = recv.table.map do |k, v|
            RubyArray.new([k, v], evaluator&.runtime&.classes&.dig("Array"))
          end
          RubyArray.new(pairs, evaluator&.runtime&.classes&.dig("Array"))
        end)

        # _inspect
        @c_dict.define_method("_inspect", BuiltinMethod.new("_inspect", 0) do |recv, evaluator:|
          RubyString.new(recv.inspect, evaluator&.runtime&.classes&.dig("String"))
        end)
      end

      def setup_range_methods
        @c_range.define_method("each", BuiltinMethod.new("each", 0) do |recv, evaluator:|
          recv.each do |val|
            evaluator.yield_to_block(val)
          end
          recv
        end)

        @c_range.define_method("to_a", BuiltinMethod.new("to_a", 0) do |recv, evaluator:|
          elements = []
          recv.each { |v| elements << v }
          RubyArray.new(elements, evaluator&.runtime&.classes&.dig("Array"))
        end)

        @c_range.define_method("to_s", BuiltinMethod.new("to_s", 0) do |recv, evaluator:|
          RubyString.new(recv.to_s, evaluator&.runtime&.classes&.dig("String"))
        end)

        # start - get first element
        @c_range.define_method("start", BuiltinMethod.new("start", 0) do |recv, evaluator:|
          recv.first
        end)

        # end - get last element
        @c_range.define_method("end", BuiltinMethod.new("end", 0) do |recv, evaluator:|
          recv.last
        end)

        # =~ (match) - check if value is in range
        @c_range.define_method("=~", BuiltinMethod.new("=~", 1) do |recv, value, evaluator:|
          in_range = false
          recv.each do |v|
            if v == value || (v.respond_to?(:value) && value.respond_to?(:value) && v.value == value.value)
              in_range = true
              break
            end
          end
          in_range ? true_value : RubyNil.instance
        end)
      end

      def setup_comparable_methods
        # between - check if value is between min and max
        @m_comparable.define_method("between", BuiltinMethod.new("between", 2) do |recv, min, max, evaluator:|
          # Use <=> for comparison
          cmp_min = call_method(recv, "<=>", [min], evaluator: evaluator)
          return RubyNil.instance if cmp_min.value < 0

          cmp_max = call_method(recv, "<=>", [max], evaluator: evaluator)
          return RubyNil.instance if cmp_max.value > 0

          true_value
        end)

        # Include Comparable in Fixnum and Float
        @c_fixnum.define_method("between", @m_comparable.lookup_method("between"))
        @c_float.define_method("between", @m_comparable.lookup_method("between"))
        @c_string.define_method("between", @m_comparable.lookup_method("between"))
      end

      def setup_module_methods
        # attr - define accessor methods
        @c_module.define_method("attr", BuiltinMethod.new("attr", -1) do |recv, *args, evaluator:|
          name = args[0]
          pub = args[1] # optional: whether to create setter too

          name_str = case name
                     when RubyString then name.value
                     when RubySymbol then name.name
                     else name.to_s
                     end

          ivar_name = "@#{name_str}"

          # Define getter method
          getter = BuiltinMethod.new(name_str, 0) do |obj, evaluator:|
            obj.ivar_get(ivar_name)
          end
          recv.define_method(name_str, getter)

          # Define setter if pub is true
          if pub && pub.truthy?
            setter_name = "#{name_str}="
            setter = BuiltinMethod.new(setter_name, 1) do |obj, value, evaluator:|
              obj.ivar_set(ivar_name, value)
              value
            end
            recv.define_method(setter_name, setter)
          end

          RubyNil.instance
        end)

        # Also define on Class
        @c_class.define_method("attr", @c_module.lookup_method("attr"))
      end

      def setup_symbol_methods
        # In Ruby 0.49, symbols were just integer IDs. We provide basic methods.

        # to_s - Ruby 0.49 returns the symbol ID as a string
        @c_symbol.define_method("to_s", BuiltinMethod.new("to_s", 0) do |recv, evaluator:|
          RubyString.new(recv.id.to_s, evaluator&.runtime&.classes&.dig("String"))
        end)

        # print - Ruby 0.49 prints the symbol ID
        @c_symbol.define_method("print", BuiltinMethod.new("print", 0) do |recv, evaluator:|
          output = recv.id.to_s
          ors = evaluator&.runtime&.globals&.dig("$\\")
          output += ors.value if ors.is_a?(RubyString)
          $stdout.print output
          RubyNil.instance
        end)

        # _inspect
        @c_symbol.define_method("_inspect", BuiltinMethod.new("_inspect", 0) do |recv, evaluator:|
          RubyString.new(recv.inspect, evaluator&.runtime&.classes&.dig("String"))
        end)

        # ==
        @c_symbol.define_method("==", BuiltinMethod.new("==", 1) do |recv, other, evaluator:|
          recv == other ? true_value : RubyNil.instance
        end)

        # id - return the symbol ID
        @c_symbol.define_method("id", BuiltinMethod.new("id", 0) do |recv, evaluator:|
          RubyFixnum.new(recv.id)
        end)

        # to_i - convert symbol to integer ID
        @c_symbol.define_method("to_i", BuiltinMethod.new("to_i", 0) do |recv, evaluator:|
          RubyFixnum.new(recv.id)
        end)

        # clone
        @c_symbol.define_method("clone", BuiltinMethod.new("clone", 0) do |recv, evaluator:|
          recv  # Symbols are immutable
        end)
      end

      def true_value
        # In Ruby 0.49, true was INT2FIX(1)
        RubyFixnum.new(1)
      end

      def call_method(receiver, method_name, args, evaluator: nil)
        klass = receiver.ruby_class || @c_object
        method = klass.lookup_method(method_name)
        method ||= @m_kernel.lookup_method(method_name)

        if method.is_a?(BuiltinMethod)
          method.call(receiver, *args, evaluator: evaluator)
        elsif method
          # Ruby method - would need evaluator to call
          raise Ruby049::RuntimeError, "Cannot call Ruby method from here"
        else
          raise Ruby049::RuntimeError, "undefined method `#{method_name}' for #{receiver.inspect}"
        end
      end

      def get_class(name)
        @classes[name]
      end

      def define_class(name, superclass_name = nil)
        superclass = superclass_name ? get_class(superclass_name) : @c_object
        klass = RubyClass.new(name: name, superclass: superclass)
        @classes[name] = klass
        @constants["%#{name}"] = klass
        klass
      end

      def define_module(name)
        mod = RubyModule.new(name: name)
        @classes[name] = mod
        @constants["%#{name}"] = mod
        mod
      end

      def get_constant(name)
        @constants[name]
      end

      def set_constant(name, value)
        @constants[name] = value
      end

      def get_global(name)
        @globals[name] || RubyNil.instance
      end

      def set_global(name, value)
        @globals[name] = value
      end

      # Create Ruby values from host Ruby values
      def wrap(value)
        case value
        when nil then RubyNil.instance
        when Integer then RubyFixnum.new(value)
        when Float then RubyFloat.new(value, @c_float)
        when String then RubyString.new(value, @c_string)
        when Array then RubyArray.new(value.map { |v| wrap(v) }, @c_array)
        when Hash
          dict = RubyDict.new(@c_dict)
          value.each { |k, v| dict[wrap(k)] = wrap(v) }
          dict
        when true then true_value
        when false then RubyNil.instance
        when Symbol then RubySymbol.intern(value.to_s)
        else value
        end
      end
    end
  end
end
