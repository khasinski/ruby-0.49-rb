# frozen_string_literal: true

module Ruby049
  module AST
    # Base class for all AST nodes
    # Mirrors the NODE struct from Ruby 0.49's node.h
    class Node
      attr_accessor :line, :filename

      def initialize(line: nil, filename: nil)
        @line = line
        @filename = filename
      end
    end

    # Program root node
    class Program < Node
      attr_accessor :body

      def initialize(body: nil, **opts)
        super(**opts)
        @body = body
      end
    end

    # NODE_BLOCK - sequence of statements
    class Block < Node
      attr_accessor :statements

      def initialize(statements: [], **opts)
        super(**opts)
        @statements = statements
      end
    end

    # NODE_IF - if/elsif/else
    class If < Node
      attr_accessor :condition, :then_body, :else_body

      def initialize(condition:, then_body: nil, else_body: nil, **opts)
        super(**opts)
        @condition = condition
        @then_body = then_body
        @else_body = else_body
      end
    end

    # NODE_UNLESS - unless/else (like if but swallows exceptions in condition!)
    class Unless < Node
      attr_accessor :condition, :then_body, :else_body

      def initialize(condition:, then_body: nil, else_body: nil, **opts)
        super(**opts)
        @condition = condition
        @then_body = then_body
        @else_body = else_body
      end
    end

    # NODE_CASE - case/when
    class Case < Node
      attr_accessor :expr, :whens

      def initialize(expr:, whens: [], **opts)
        super(**opts)
        @expr = expr
        @whens = whens
      end
    end

    # NODE_WHEN - when clause in case
    class When < Node
      attr_accessor :conditions, :body, :next_when

      def initialize(conditions: [], body: nil, next_when: nil, **opts)
        super(**opts)
        @conditions = conditions
        @body = body
        @next_when = next_when
      end
    end

    # NODE_WHILE - while loop
    class While < Node
      attr_accessor :condition, :body

      def initialize(condition:, body: nil, **opts)
        super(**opts)
        @condition = condition
        @body = body
      end
    end

    # NODE_UNTIL - until loop (like while but swallows exceptions!)
    class Until < Node
      attr_accessor :condition, :body

      def initialize(condition:, body: nil, **opts)
        super(**opts)
        @condition = condition
        @body = body
      end
    end

    # NODE_FOR - for loop (calls 'each' on the iterable)
    class For < Node
      attr_accessor :variable, :iterable, :body

      def initialize(variable:, iterable:, body: nil, **opts)
        super(**opts)
        @variable = variable
        @iterable = iterable
        @body = body
      end
    end

    # NODE_DO - block iteration: do expr [using var]; body end
    class Do < Node
      attr_accessor :expr, :variable, :body

      def initialize(expr:, variable: nil, body: nil, **opts)
        super(**opts)
        @expr = expr
        @variable = variable
        @body = body
      end
    end

    # NODE_PROT - protect/resque/ensure (like begin/rescue/ensure)
    class Protect < Node
      attr_accessor :body, :rescue_body, :ensure_body

      def initialize(body: nil, rescue_body: nil, ensure_body: nil, **opts)
        super(**opts)
        @body = body
        @rescue_body = rescue_body
        @ensure_body = ensure_body
      end
    end

    # NODE_AND - && operator
    class And < Node
      attr_accessor :left, :right

      def initialize(left:, right:, **opts)
        super(**opts)
        @left = left
        @right = right
      end
    end

    # NODE_OR - || operator
    class Or < Node
      attr_accessor :left, :right

      def initialize(left:, right:, **opts)
        super(**opts)
        @left = left
        @right = right
      end
    end

    # NODE_DOT3 - flip-flop operator (...)
    class FlipFlop < Node
      attr_accessor :begin_expr, :end_expr
      attr_accessor :state  # Mutable state for flip-flop

      def initialize(begin_expr:, end_expr:, **opts)
        super(**opts)
        @begin_expr = begin_expr
        @end_expr = end_expr
        @state = false
      end
    end

    # Assignment nodes

    # NODE_LASGN - local variable assignment
    class LocalAssign < Node
      attr_accessor :name, :value

      def initialize(name:, value:, **opts)
        super(**opts)
        @name = name
        @value = value
      end
    end

    # NODE_GASGN - global variable assignment
    class GlobalAssign < Node
      attr_accessor :name, :value

      def initialize(name:, value:, **opts)
        super(**opts)
        @name = name
        @value = value
      end
    end

    # NODE_IASGN - instance variable assignment
    class InstanceAssign < Node
      attr_accessor :name, :value

      def initialize(name:, value:, **opts)
        super(**opts)
        @name = name
        @value = value
      end
    end

    # NODE_CASGN - constant assignment
    class ConstAssign < Node
      attr_accessor :name, :value

      def initialize(name:, value:, **opts)
        super(**opts)
        @name = name
        @value = value
      end
    end

    # NODE_MASGN - multiple assignment
    class MultiAssign < Node
      attr_accessor :targets, :value

      def initialize(targets: [], value:, **opts)
        super(**opts)
        @targets = targets
        @value = value
      end
    end

    # Variable reference nodes

    # NODE_LVAR - local variable reference
    class LocalVar < Node
      attr_accessor :name

      def initialize(name:, **opts)
        super(**opts)
        @name = name
      end
    end

    # NODE_GVAR - global variable reference
    class GlobalVar < Node
      attr_accessor :name

      def initialize(name:, **opts)
        super(**opts)
        @name = name
      end
    end

    # NODE_IVAR - instance variable reference
    class InstanceVar < Node
      attr_accessor :name

      def initialize(name:, **opts)
        super(**opts)
        @name = name
      end
    end

    # NODE_MVAR - method variable (identifier that might be a method call)
    class MethodVar < Node
      attr_accessor :name

      def initialize(name:, **opts)
        super(**opts)
        @name = name
      end
    end

    # NODE_CVAR - constant variable (before cached)
    class ConstVar < Node
      attr_accessor :name

      def initialize(name:, **opts)
        super(**opts)
        @name = name
      end
    end

    # NODE_SELF
    class Self < Node
    end

    # NODE_NIL
    class Nil < Node
    end

    # Literal nodes

    # NODE_LIT - literal value (number, symbol, regexp)
    class Literal < Node
      attr_accessor :value

      def initialize(value:, **opts)
        super(**opts)
        @value = value
      end
    end

    # NODE_STR - string literal
    class StringLit < Node
      attr_accessor :value

      def initialize(value:, **opts)
        super(**opts)
        @value = value
      end
    end

    # NODE_ARRAY - array literal
    class ArrayLit < Node
      attr_accessor :elements

      def initialize(elements: [], **opts)
        super(**opts)
        @elements = elements
      end
    end

    # NODE_ZARRAY - empty array
    class EmptyArray < Node
    end

    # NODE_HASH - hash literal
    class HashLit < Node
      attr_accessor :pairs  # Array of [key, value] pairs

      def initialize(pairs: [], **opts)
        super(**opts)
        @pairs = pairs
      end
    end

    # Method call nodes

    # NODE_CALL - method call with receiver
    class Call < Node
      attr_accessor :receiver, :method_name, :arguments

      def initialize(receiver:, method_name:, arguments: [], **opts)
        super(**opts)
        @receiver = receiver
        @method_name = method_name
        @arguments = arguments
      end
    end

    # NODE_CALL2 - method call (used internally for some cases)
    class Call2 < Call
    end

    # NODE_SUPER - super with arguments
    class Super < Node
      attr_accessor :arguments

      def initialize(arguments: [], **opts)
        super(**opts)
        @arguments = arguments
      end
    end

    # NODE_ZSUPER - super without arguments (uses current method's args)
    class ZSuper < Node
    end

    # Control flow nodes

    # NODE_BREAK
    class Break < Node
    end

    # NODE_CONTINUE (modern Ruby's 'next')
    class Continue < Node
    end

    # NODE_REDO
    class Redo < Node
    end

    # NODE_RETRY
    class Retry < Node
    end

    # NODE_RETURN
    class Return < Node
      attr_accessor :value

      def initialize(value: nil, **opts)
        super(**opts)
        @value = value
      end
    end

    # NODE_YIELD
    class Yield < Node
      attr_accessor :value

      def initialize(value: nil, **opts)
        super(**opts)
        @value = value
      end
    end

    # Definition nodes

    # NODE_DEFN - method definition
    class DefMethod < Node
      attr_accessor :name, :params, :body, :scope

      def initialize(name:, params: nil, body: nil, scope: :method, **opts)
        super(**opts)
        @name = name
        @params = params
        @body = body
        @scope = scope  # :method or :func
      end
    end

    # NODE_DEFS - singleton method definition
    class DefSingleton < Node
      attr_accessor :receiver, :name, :params, :body

      def initialize(receiver:, name:, params: nil, body: nil, **opts)
        super(**opts)
        @receiver = receiver
        @name = name
        @params = params
        @body = body
      end
    end

    # NODE_ARGS - method arguments
    class Args < Node
      attr_accessor :required, :rest

      def initialize(required: [], rest: nil, **opts)
        super(**opts)
        @required = required
        @rest = rest
      end
    end

    # NODE_CLASS - class definition
    class ClassDef < Node
      attr_accessor :name, :superclass, :body

      def initialize(name:, superclass: nil, body: nil, **opts)
        super(**opts)
        @name = name
        @superclass = superclass
        @body = body
      end
    end

    # NODE_MODULE - module definition
    class ModuleDef < Node
      attr_accessor :name, :body

      def initialize(name:, body: nil, **opts)
        super(**opts)
        @name = name
        @body = body
      end
    end

    # NODE_INC - include module
    class Include < Node
      attr_accessor :module_name

      def initialize(module_name:, **opts)
        super(**opts)
        @module_name = module_name
      end
    end

    # NODE_ALIAS - method alias
    class Alias < Node
      attr_accessor :new_name, :old_name

      def initialize(new_name:, old_name:, **opts)
        super(**opts)
        @new_name = new_name
        @old_name = old_name
      end
    end

    # NODE_UNDEF - undefine method
    class Undef < Node
      attr_accessor :name

      def initialize(name:, **opts)
        super(**opts)
        @name = name
      end
    end

    # NODE_SCOPE - scope wrapper for methods/classes
    class Scope < Node
      attr_accessor :local_vars, :body

      def initialize(local_vars: [], body: nil, **opts)
        super(**opts)
        @local_vars = local_vars
        @body = body
      end
    end

    # NODE_ATTRSET - attribute setter
    class AttrSet < Node
      attr_accessor :name

      def initialize(name:, **opts)
        super(**opts)
        @name = name
      end
    end

    # Range node (from .. operator as a method call result)
    class Range < Node
      attr_accessor :begin_expr, :end_expr, :exclusive

      def initialize(begin_expr:, end_expr:, exclusive: false, **opts)
        super(**opts)
        @begin_expr = begin_expr
        @end_expr = end_expr
        @exclusive = exclusive
      end
    end
  end
end
