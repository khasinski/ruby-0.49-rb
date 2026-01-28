# frozen_string_literal: true

module Ruby049
  module Evaluator
    # Tree-walking interpreter for Ruby 0.49
    # Based on eval.c from the original implementation
    class Evaluator
      attr_reader :runtime, :block

      def initialize(runtime)
        @runtime = runtime
        @env_stack = []
        @current_class = runtime.classes["Object"]
        @block = nil
        @in_method = false

        # Initialize environment
        push_env(
          self_value: runtime.top_self,
          local_vars: {},
          current_module: runtime.classes["Object"]
        )
      end

      def evaluate(node)
        return Runtime::RubyNil.instance if node.nil?

        case node
        when AST::Program
          evaluate(node.body)

        when AST::Block
          result = Runtime::RubyNil.instance
          node.statements.each do |stmt|
            result = evaluate(stmt)
          end
          result

        when AST::Nil
          Runtime::RubyNil.instance

        when AST::Self
          current_self

        when AST::Literal
          value = node.value
          case value
          when Integer
            Runtime::RubyFixnum.new(value)
          when Float
            Runtime::RubyFloat.new(value, @runtime.classes["Float"])
          when Array
            # Symbol or Regexp
            case value[0]
            when :symbol
              Runtime::RubySymbol.intern(value[1])
            when :regexp
              Runtime::RubyRegexp.new(value[1], @runtime.classes["Regexp"])
            else
              @runtime.wrap(value)
            end
          else
            @runtime.wrap(value)
          end

        when AST::StringLit
          Runtime::RubyString.new(node.value, @runtime.classes["String"])

        when AST::ArrayLit
          elements = node.elements.map { |e| evaluate(e) }
          Runtime::RubyArray.new(elements, @runtime.classes["Array"])

        when AST::EmptyArray
          Runtime::RubyArray.new([], @runtime.classes["Array"])

        when AST::HashLit
          dict = Runtime::RubyDict.new(@runtime.classes["Dict"])
          node.pairs.each do |key_node, value_node|
            key = evaluate(key_node)
            value = evaluate(value_node)
            dict[key] = value
          end
          dict

        when AST::LocalVar
          get_local(node.name)

        when AST::GlobalVar
          @runtime.get_global(node.name)

        when AST::InstanceVar
          current_self.ivar_get(node.name)

        when AST::ConstVar
          @runtime.get_constant(node.name) || raise(RuntimeError, "undefined constant #{node.name}")

        when AST::MethodVar
          # In Ruby 0.49, MVAR first checks the class table, then calls as method
          # See rb_mvar_get in variable.c - it looks up class_tbl first
          if (klass = @runtime.get_class(node.name))
            klass
          else
            # If not a class, try calling as a method on self
            call_method(current_self, node.name, [])
          end

        when AST::LocalAssign
          value = evaluate(node.value)
          set_local(node.name, value)
          value

        when AST::GlobalAssign
          value = evaluate(node.value)
          @runtime.set_global(node.name, value)
          value

        when AST::InstanceAssign
          value = evaluate(node.value)
          current_self.ivar_set(node.name, value)
          value

        when AST::ConstAssign
          if @in_method
            raise RuntimeError, "class constant assigned in method body"
          end
          value = evaluate(node.value)
          @runtime.set_constant(node.name, value)
          value

        when AST::MultiAssign
          # node.value may be a Ruby Array of AST nodes (for a, b = 1, 2)
          # or a single AST node (for a, b = some_array)
          if node.value.is_a?(Array)
            if node.value.length == 1
              # Single value wrapped in array - evaluate and unpack
              value = evaluate(node.value[0])
              values = case value
                       when Runtime::RubyArray then value.elements
                       else [value]
                       end
            else
              # Multiple values on RHS: evaluate each one
              values = node.value.map { |v| evaluate(v) }
            end
          else
            # Single value on RHS: evaluate and convert to array
            value = evaluate(node.value)
            values = case value
                     when Runtime::RubyArray then value.elements
                     else [value]
                     end
          end

          node.targets.each_with_index do |target, i|
            val = values[i] || Runtime::RubyNil.instance
            assign_target(target, val)
          end
          value

        when AST::If
          condition_result = evaluate(node.condition)
          if condition_result.truthy?
            evaluate(node.then_body)
          else
            evaluate(node.else_body)
          end

        when AST::Unless
          # Ruby 0.49's unless catches exceptions in the condition!
          begin
            condition_result = evaluate(node.condition)
          rescue Ruby049::RuntimeError
            condition_result = Runtime::RubyNil.instance
          end

          if !condition_result.truthy?
            evaluate(node.then_body)
          else
            evaluate(node.else_body)
          end

        when AST::Case
          case_value = evaluate(node.expr)
          result = Runtime::RubyNil.instance

          node.whens.each do |when_clause|
            if when_clause.conditions.nil?
              # else clause
              result = evaluate(when_clause.body)
              break
            end

            matched = when_clause.conditions.any? do |cond|
              cond_val = evaluate(cond)
              # In Ruby 0.49, case uses =~ not ===
              match_result = call_method(cond_val, "=~", [case_value])
              match_result.truthy?
            end

            if matched
              result = evaluate(when_clause.body)
              break
            end
          end
          result

        when AST::While
          loop do
            condition_result = evaluate(node.condition)
            break unless condition_result.truthy?

            begin
              evaluate(node.body)
            rescue BreakException
              break
            rescue ContinueException
              next
            rescue RedoException
              redo
            end
          end
          Runtime::RubyNil.instance

        when AST::Until
          # Ruby 0.49's until catches exceptions in the condition!
          loop do
            begin
              condition_result = evaluate(node.condition)
            rescue Ruby049::RuntimeError
              condition_result = Runtime::RubyNil.instance
            end

            break if condition_result.truthy?

            begin
              evaluate(node.body)
            rescue BreakException
              break
            rescue ContinueException
              next
            rescue RedoException
              redo
            end
          end
          Runtime::RubyNil.instance

        when AST::For
          iterable = evaluate(node.iterable)
          # for loop calls 'each' on the iterable
          saved_block = @block
          @block = BlockInfo.new(
            variable: node.variable,
            body: node.body,
            env: current_env.dup
          )

          begin
            result = call_method(iterable, "each", [])
          rescue BreakException
            result = Runtime::RubyNil.instance
          ensure
            @block = saved_block
          end

          result

        when AST::Do
          # do expr [using var]; body end
          # IMPORTANT: Set up block BEFORE evaluating expr, because expr may call yield
          saved_block = @block
          @block = BlockInfo.new(
            variable: node.variable,
            body: node.body,
            env: current_env.dup
          )

          begin
            # Now evaluate the iterator expression - it will call yield with our block
            result = evaluate(node.expr)
          rescue BreakException
            result = Runtime::RubyNil.instance
          ensure
            @block = saved_block
          end

          result

        when AST::Protect
          result = nil
          begin
            result = evaluate(node.body)
          rescue Ruby049::RuntimeError, Ruby049::Error => e
            if node.rescue_body
              begin
                result = evaluate(node.rescue_body)
              rescue RetryException
                retry
              end
            else
              raise
            end
          ensure
            evaluate(node.ensure_body) if node.ensure_body
          end
          result || Runtime::RubyNil.instance

        when AST::And
          left = evaluate(node.left)
          return Runtime::RubyNil.instance unless left.truthy?
          evaluate(node.right)

        when AST::Or
          left = evaluate(node.left)
          return left if left.truthy?
          evaluate(node.right)

        when AST::FlipFlop
          # The flip-flop operator (...)
          if !node.state
            if evaluate(node.begin_expr).truthy?
              node.state = true
              @runtime.true_value
            else
              Runtime::RubyNil.instance
            end
          else
            if evaluate(node.end_expr).truthy?
              node.state = false
            end
            @runtime.true_value
          end

        when AST::Call
          receiver = node.receiver ? evaluate(node.receiver) : current_self

          # Handle splat arguments
          args = []
          node.arguments.each do |arg|
            if arg.is_a?(Array) && arg[0] == :splat
              splat_val = evaluate(arg[1])
              if splat_val.is_a?(Runtime::RubyArray)
                args.concat(splat_val.elements)
              else
                args << splat_val
              end
            else
              args << evaluate(arg)
            end
          end

          call_method(receiver, node.method_name, args)

        when AST::Super
          # super with explicit arguments
          args = node.arguments.map { |arg| evaluate(arg) }
          call_super(args)

        when AST::ZSuper
          # super with implicit arguments (use current method's args)
          args = current_env[:argv] || []
          call_super(args)

        when AST::Yield
          value = node.value ? evaluate(node.value) : Runtime::RubyNil.instance
          yield_to_block(value)

        when AST::Break
          raise BreakException.new

        when AST::Continue
          raise ContinueException.new

        when AST::Redo
          raise RedoException.new

        when AST::Retry
          raise RetryException.new

        when AST::Return
          value = node.value ? evaluate(node.value) : Runtime::RubyNil.instance
          raise ReturnException.new(value)

        when AST::DefMethod
          method = Runtime::RubyMethod.new(
            name: node.name,
            params: node.params,
            body: node.body,
            owner: @current_class,
            scope: node.scope
          )
          @current_class.define_method(node.name, method)
          Runtime::RubyNil.instance

        when AST::DefSingleton
          receiver = evaluate(node.receiver)
          method = Runtime::RubyMethod.new(
            name: node.name,
            params: node.params,
            body: node.body,
            owner: receiver.singleton_class,
            scope: :method
          )
          receiver.singleton_class.define_method(node.name, method)
          Runtime::RubyNil.instance

        when AST::ClassDef
          superclass = if node.superclass
                         @runtime.get_class(node.superclass) ||
                           raise(RuntimeError, "undefined superclass #{node.superclass}")
                       else
                         @runtime.classes["Object"]
                       end

          klass = @runtime.define_class(node.name, superclass&.name)

          saved_class = @current_class
          saved_self = current_self

          @current_class = klass
          push_env(
            self_value: klass,
            local_vars: {},
            current_module: klass
          )

          begin
            evaluate(node.body)
          ensure
            pop_env
            @current_class = saved_class
          end

          Runtime::RubyNil.instance

        when AST::ModuleDef
          mod = @runtime.define_module(node.name)

          saved_class = @current_class
          @current_class = mod

          push_env(
            self_value: mod,
            local_vars: {},
            current_module: mod
          )

          begin
            evaluate(node.body)
          ensure
            pop_env
            @current_class = saved_class
          end

          Runtime::RubyNil.instance

        when AST::Include
          mod = @runtime.get_class(node.module_name)
          raise RuntimeError, "undefined module #{node.module_name}" unless mod

          # Mix in the module's methods
          if mod.is_a?(Runtime::RubyModule)
            mod.methods.each do |name, method|
              @current_class.define_method(name, method)
            end
          end

          Runtime::RubyNil.instance

        when AST::Alias
          method = @current_class.lookup_method(node.old_name)
          raise RuntimeError, "undefined method `#{node.old_name}'" unless method
          @current_class.define_method(node.new_name, method)
          Runtime::RubyNil.instance

        when AST::Undef
          @current_class.define_method(node.name, :undef)
          Runtime::RubyNil.instance

        when AST::Scope
          push_env(
            self_value: current_self,
            local_vars: {},
            current_module: current_env[:current_module]
          )
          begin
            evaluate(node.body)
          ensure
            pop_env
          end

        when AST::Range
          first = evaluate(node.begin_expr)
          last = evaluate(node.end_expr)
          Runtime::RubyRange.new(first, last, node.exclusive, @runtime.classes["Range"])

        else
          raise RuntimeError, "Unknown node type: #{node.class}"
        end
      end

      def yield_to_block(value)
        unless @block
          raise RuntimeError, "yield called out of iterator"
        end

        # Ruby 0.49 blocks share variables with their enclosing scope
        # We push the block's captured env (which shares local_vars with outer scope)
        # and assign the block variable into that shared scope

        saved_env_stack = @env_stack.dup

        # Push the block's environment - this shares local_vars with outer scope
        push_env(@block.env)

        # Assign block variable into the shared local_vars
        if @block.variable
          assign_target(@block.variable, value)
        end

        begin
          result = evaluate(@block.body)
        rescue ContinueException
          result = Runtime::RubyNil.instance
        ensure
          @env_stack = saved_env_stack
        end

        result
      end

      private

      def push_env(env)
        @env_stack.push(env)
      end

      def pop_env
        @env_stack.pop
      end

      def current_env
        @env_stack.last || {}
      end

      def current_self
        current_env[:self_value] || @runtime.top_self
      end

      def get_local(name)
        current_env[:local_vars]&.[](name) || Runtime::RubyNil.instance
      end

      def set_local(name, value)
        current_env[:local_vars] ||= {}
        current_env[:local_vars][name] = value
      end

      def assign_target(target, value)
        case target
        when AST::LocalAssign
          set_local(target.name, value)
        when AST::GlobalAssign
          @runtime.set_global(target.name, value)
        when AST::InstanceAssign
          current_self.ivar_set(target.name, value)
        when AST::ConstAssign
          @runtime.set_constant(target.name, value)
        when AST::Call
          # Array or attribute assignment in multi-assign
          receiver = evaluate(target.receiver)
          args = target.arguments.map { |a| evaluate(a) }
          args << value
          call_method(receiver, target.method_name, args)
        end
      end

      def call_method(receiver, method_name, args)
        # Find the method
        klass = get_class_of(receiver)
        method = klass&.lookup_method(method_name)

        # Check Kernel module for global functions
        method ||= @runtime.classes["Kernel"]&.lookup_method(method_name)

        unless method
          raise RuntimeError, "undefined method `#{method_name}' for #{receiver.inspect}(#{klass&.name || 'Object'})"
        end

        if method == :undef
          raise RuntimeError, "undefined method `#{method_name}'"
        end

        case method
        when Runtime::BuiltinMethod
          method.call(receiver, *args, evaluator: self)

        when Runtime::RubyMethod
          call_ruby_method(receiver, method, args)

        else
          raise RuntimeError, "invalid method type"
        end
      end

      def call_ruby_method(receiver, method, args)
        saved_in_method = @in_method
        @in_method = true

        push_env(
          self_value: receiver,
          local_vars: {},
          current_module: method.owner,
          last_class: method.owner,
          last_func: method.name,
          argv: args
        )

        begin
          # Bind parameters
          if method.params
            bind_parameters(method.params, args)
          end

          # Execute method body
          result = evaluate(method.body)

        rescue ReturnException => e
          result = e.value

        ensure
          pop_env
          @in_method = saved_in_method
        end

        result
      end

      def bind_parameters(params, args)
        return unless params

        # Bind required params
        params.required.each_with_index do |name, i|
          value = args[i] || Runtime::RubyNil.instance
          set_local(name, value)
        end

        # Bind rest param
        if params.rest
          rest_start = params.required.length
          rest_values = args[rest_start..] || []
          set_local(params.rest, Runtime::RubyArray.new(rest_values, @runtime.classes["Array"]))
        end
      end

      def call_super(args)
        last_class = current_env[:last_class]
        last_func = current_env[:last_func]

        unless last_class && last_func
          raise RuntimeError, "super called outside of method"
        end

        superclass = last_class.superclass
        unless superclass
          raise RuntimeError, "no superclass"
        end

        method = superclass.lookup_method(last_func)
        unless method
          raise RuntimeError, "super: no superclass method `#{last_func}'"
        end

        call_ruby_method(current_self, method, args)
      end

      def get_class_of(obj)
        case obj
        when Runtime::RubyFixnum
          obj.ruby_class ||= @runtime.classes["Fixnum"]
        when Runtime::RubyFloat
          obj.ruby_class || @runtime.classes["Float"]
        when Runtime::RubyString
          obj.ruby_class || @runtime.classes["String"]
        when Runtime::RubyArray
          obj.ruby_class || @runtime.classes["Array"]
        when Runtime::RubyDict
          obj.ruby_class || @runtime.classes["Dict"]
        when Runtime::RubyRange
          obj.ruby_class || @runtime.classes["Range"]
        when Runtime::RubyRegexp
          obj.ruby_class || @runtime.classes["Regexp"]
        when Runtime::RubySymbol
          obj.ruby_class ||= @runtime.classes["Symbol"]
        when Runtime::RubyNil
          @runtime.classes["Nil"]
        when Runtime::RubyClass
          @runtime.classes["Class"]
        when Runtime::RubyModule
          @runtime.classes["Module"]
        when Runtime::RubyObject
          obj.ruby_class || @runtime.classes["Object"]
        else
          @runtime.classes["Object"]
        end
      end
    end

    # Block information for iterators
    class BlockInfo
      attr_reader :variable, :body, :env

      def initialize(variable:, body:, env:)
        @variable = variable
        @body = body
        @env = env
      end
    end

    # Control flow exceptions
    class BreakException < StandardError; end
    class ContinueException < StandardError; end
    class RedoException < StandardError; end
    class RetryException < StandardError; end

    class ReturnException < StandardError
      attr_reader :value

      def initialize(value)
        @value = value
        super("return")
      end
    end
  end
end
