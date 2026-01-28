# frozen_string_literal: true

module Ruby049
  module Parser
    # Hand-written recursive descent parser for Ruby 0.49
    # Based on the grammar in parse.y
    class Parser
      include TokenType

      # Operators that can be defined as methods
      OPERATORS = %w[
        :: .. | ^ & <=> == != =~ !~ > >= < <=
        << >> + - * / % ** ! ~ !@ ~@ -@ +@ [] []=
      ].freeze

      def initialize(lexer)
        @lexer = lexer
        @current_token = nil
        @local_vars = [[]]  # Stack of local variable scopes
        @in_class = false
        @in_method = false
        @in_single = 0
        advance
      end

      def parse
        program = parse_program
        expect(EOF)
        program
      end

      private

      def advance
        @current_token = @lexer.next_token
      end

      def current_type
        @current_token.type
      end

      def current_value
        @current_token.value
      end

      def current_line
        @current_token.line
      end

      def filename
        @lexer.filename
      end

      def expect(type)
        if current_type != type
          raise SyntaxError, "#{filename}:#{current_line}: expected #{type}, got #{current_type}"
        end
        token = @current_token
        advance
        token
      end

      def accept(type)
        if current_type == type
          token = @current_token
          advance
          token
        end
      end

      def accept_any(*types)
        if types.include?(current_type)
          token = @current_token
          advance
          token
        end
      end

      def skip_newlines
        while current_type == NEWLINE
          advance
        end
      end

      def skip_term
        while current_type == NEWLINE || current_type == SEMICOLON
          advance
        end
      end

      def at_term?
        [NEWLINE, SEMICOLON, EOF].include?(current_type)
      end

      def node_opts
        { line: current_line, filename: filename }
      end

      def push_local_scope
        @local_vars.push([])
      end

      def pop_local_scope
        @local_vars.pop
      end

      def add_local_var(name)
        @local_vars.last << name unless @local_vars.last.include?(name)
      end

      def local_var?(name)
        @local_vars.last.include?(name)
      end

      # program := compexpr
      def parse_program
        body = parse_compexpr
        AST::Program.new(body: body, **node_opts)
      end

      # compexpr := exprs [endline]
      def parse_compexpr
        exprs = parse_exprs
        skip_term
        exprs
      end

      # exprs := [[exprs endline] expr]
      def parse_exprs
        skip_term
        return nil if at_end_keyword? || current_type == EOF

        statements = []
        loop do
          break if at_end_keyword? || current_type == EOF

          expr = parse_expr
          statements << expr if expr

          break unless current_type == NEWLINE || current_type == SEMICOLON
          skip_term
          break if at_end_keyword? || current_type == EOF
        end

        return nil if statements.empty?
        return statements.first if statements.length == 1
        AST::Block.new(statements: statements, **node_opts)
      end

      def at_end_keyword?
        [END_KW, ELSE, ELSIF, WHEN, RESQUE, ENSURE].include?(current_type)
      end

      # expr - top level expression including definitions
      def parse_expr
        case current_type
        when CLASS
          parse_class_def
        when MODULE
          parse_module_def
        when DEF
          parse_def
        when UNDEF
          parse_undef
        when INCLUDE
          parse_include
        else
          # Check for multiple assignment
          if looks_like_multi_assign?
            parse_multi_assign
          else
            parse_expr2
          end
        end
      end

      def looks_like_multi_assign?
        # This is a simplified check - proper implementation would need lookahead
        return false unless [IDENTIFIER, IVAR, GVAR, CONSTANT].include?(current_type)

        # Save state and look ahead
        saved_pos = @lexer.instance_variable_get(:@pos)
        saved_line = @lexer.instance_variable_get(:@line)
        saved_col = @lexer.instance_variable_get(:@column)
        saved_token = @current_token

        # Skip first identifier
        advance

        # Check if followed by comma
        result = current_type == COMMA

        # Restore state
        @lexer.instance_variable_set(:@pos, saved_pos)
        @lexer.instance_variable_set(:@line, saved_line)
        @lexer.instance_variable_set(:@column, saved_col)
        @current_token = saved_token

        result
      end

      # class IDENTIFIER [: IDENTIFIER] compexpr end
      def parse_class_def
        expect(CLASS)
        name = expect(IDENTIFIER).value
        superclass = nil
        if accept(COLON)
          superclass = expect(IDENTIFIER).value
        end

        if @in_class || @in_method || @in_single > 0
          raise SyntaxError, "#{filename}:#{current_line}: nested class definition"
        end

        @in_class = true
        push_local_scope
        skip_term
        body = parse_compexpr
        expect(END_KW)
        accept_end_mark(CLASS)
        pop_local_scope
        @in_class = false

        AST::ClassDef.new(name: name, superclass: superclass, body: body, **node_opts)
      end

      # module IDENTIFIER compexpr end
      def parse_module_def
        expect(MODULE)
        name = expect(IDENTIFIER).value

        if @in_class
          raise SyntaxError, "#{filename}:#{current_line}: nested module definition"
        end

        @in_class = true
        push_local_scope
        skip_term
        body = parse_compexpr
        expect(END_KW)
        accept_end_mark(MODULE)
        pop_local_scope
        @in_class = false

        AST::ModuleDef.new(name: name, body: body, **node_opts)
      end

      # def [func] fname f_arglist compexpr end
      # def singleton '.' fname f_arglist compexpr end
      # def fname fname (alias)
      def parse_def
        expect(DEF)

        # Check for 'func' keyword
        scope = :method
        if accept(FUNC)
          scope = :func
        end

        # Parse first name
        name = parse_fname

        # Check if this is an alias (def fname fname)
        if [IDENTIFIER, IVAR].include?(current_type) || operator_token?
          old_name = parse_fname
          return AST::Alias.new(new_name: name, old_name: old_name, **node_opts)
        end

        # Check for singleton method (def expr.name)
        if accept(DOT)
          # This is a singleton method definition
          # The 'name' we parsed is actually the receiver
          receiver_name = name
          receiver = case receiver_name
                     when "self"
                       AST::Self.new(**node_opts)
                     when "nil"
                       AST::Nil.new(**node_opts)
                     else
                       AST::LocalVar.new(name: receiver_name, **node_opts)
                     end
          name = parse_fname

          if @in_method || @in_single > 0
            raise SyntaxError, "#{filename}:#{current_line}: nested method definition"
          end

          @in_single += 1
          push_local_scope
          params = parse_f_arglist
          body = parse_compexpr
          expect(END_KW)
          accept_end_mark(DEF)
          pop_local_scope
          @in_single -= 1

          return AST::DefSingleton.new(
            receiver: receiver,
            name: name,
            params: params,
            body: body,
            **node_opts
          )
        end

        # Regular method definition
        if @in_method || @in_single > 0
          raise SyntaxError, "#{filename}:#{current_line}: nested method definition"
        end

        @in_method = true
        push_local_scope
        params = parse_f_arglist
        body = parse_compexpr
        expect(END_KW)
        accept_end_mark(DEF)
        pop_local_scope
        @in_method = false

        AST::DefMethod.new(name: name, params: params, body: body, scope: scope, **node_opts)
      end

      def parse_fname
        if operator_token?
          parse_operator_name
        elsif current_type == IVAR
          name = current_value
          advance
          name
        elsif current_type == IDENTIFIER
          name = current_value
          advance
          # Check for setter (name=)
          if accept(EQUALS)
            name = "#{name}="
          end
          name
        else
          raise SyntaxError, "#{filename}:#{current_line}: expected method name"
        end
      end

      def operator_token?
        [
          COLON2, DOT2, PIPE, CARET, AMPERSAND, CMP, EQ, NEQ,
          MATCH, NMATCH, GT, GEQ, LT, LEQ, LSHFT, RSHFT,
          PLUS, MINUS, STAR, SLASH, PERCENT, POW, BANG, TILDE
        ].include?(current_type) ||
          (current_type == LBRACKET && @lexer.peek_token.type == RBRACKET)
      end

      def parse_operator_name
        case current_type
        when COLON2
          advance
          "::"
        when DOT2
          advance
          ".."
        when PIPE
          advance
          "|"
        when CARET
          advance
          "^"
        when AMPERSAND
          advance
          "&"
        when CMP
          advance
          "<=>"
        when EQ
          advance
          "=="
        when NEQ
          advance
          "!="
        when MATCH
          advance
          "=~"
        when NMATCH
          advance
          "!~"
        when GT
          advance
          ">"
        when GEQ
          advance
          ">="
        when LT
          advance
          "<"
        when LEQ
          advance
          "<="
        when LSHFT
          advance
          "<<"
        when RSHFT
          advance
          ">>"
        when PLUS
          advance
          if accept(AT)
            "+@"
          else
            "+"
          end
        when MINUS
          advance
          if accept(AT)
            "-@"
          else
            "-"
          end
        when STAR
          advance
          "*"
        when SLASH
          advance
          "/"
        when PERCENT
          advance
          "%"
        when POW
          advance
          "**"
        when BANG
          advance
          if accept(AT)
            "!@"
          else
            "!"
          end
        when TILDE
          advance
          if accept(AT)
            "~@"
          else
            "~"
          end
        when LBRACKET
          advance
          expect(RBRACKET)
          if accept(EQUALS)
            "[]="
          else
            "[]"
          end
        else
          raise SyntaxError, "#{filename}:#{current_line}: expected operator"
        end
      end

      # f_arglist := '(' f_args ')' | endline
      def parse_f_arglist
        if accept(LPAREN)
          args = parse_f_args
          expect(RPAREN)
          args
        else
          skip_term
          nil
        end
      end

      # f_args := [f_arg [',' rest_arg] | rest_arg]
      def parse_f_args
        return nil if current_type == RPAREN

        if accept(STAR)
          # rest_arg only
          rest = expect(IDENTIFIER).value
          add_local_var(rest)
          return AST::Args.new(required: [], rest: rest, **node_opts)
        end

        required = []
        rest = nil

        # Parse required args
        if current_type == IDENTIFIER
          name = expect(IDENTIFIER).value
          add_local_var(name)
          required << name

          while accept(COMMA)
            if accept(STAR)
              rest = expect(IDENTIFIER).value
              add_local_var(rest)
              break
            end
            name = expect(IDENTIFIER).value
            add_local_var(name)
            required << name
          end
        end

        AST::Args.new(required: required, rest: rest, **node_opts)
      end

      # undef fname
      def parse_undef
        expect(UNDEF)
        name = parse_fname
        AST::Undef.new(name: name, **node_opts)
      end

      # include inc_list
      def parse_include
        expect(INCLUDE)
        if @in_method || @in_single > 0
          raise SyntaxError, "#{filename}:#{current_line}: include appeared in method definition"
        end

        includes = []
        name = expect(IDENTIFIER).value
        includes << AST::Include.new(module_name: name, **node_opts)

        while accept(COMMA)
          name = expect(IDENTIFIER).value
          includes << AST::Include.new(module_name: name, **node_opts)
        end

        return includes.first if includes.length == 1
        AST::Block.new(statements: includes, **node_opts)
      end

      # mlhs '=' args
      def parse_multi_assign
        targets = []
        targets << parse_lhs
        while accept(COMMA)
          break if at_term? || current_type == EQUALS
          targets << parse_lhs
        end
        expect(EQUALS)
        value = parse_args
        AST::MultiAssign.new(targets: targets, value: value, **node_opts)
      end

      def parse_lhs
        case current_type
        when IDENTIFIER
          name = current_value
          add_local_var(name)
          advance
          AST::LocalAssign.new(name: name, value: nil, **node_opts)
        when GVAR
          name = current_value
          advance
          AST::GlobalAssign.new(name: name, value: nil, **node_opts)
        when IVAR
          name = current_value
          advance
          AST::InstanceAssign.new(name: name, value: nil, **node_opts)
        when CONSTANT
          name = current_value
          advance
          AST::ConstAssign.new(name: name, value: nil, **node_opts)
        else
          raise SyntaxError, "#{filename}:#{current_line}: expected variable on left side of assignment"
        end
      end

      def accept_end_mark(expected)
        # Optional end tag: end if, end class, etc.
        case current_type
        when CLASS, MODULE, DEF, FUNC, IF, UNLESS, CASE, WHILE, UNTIL, FOR, DO, PROTECT
          actual = current_type
          advance
          if actual != expected
            # Warning but continue (as original Ruby 0.49 did)
          end
        end
      end

      # expr2 - expression with control flow
      def parse_expr2
        case current_type
        when IF
          parse_if
        when UNLESS
          parse_unless
        when CASE
          parse_case
        when WHILE
          parse_while
        when UNTIL
          parse_until
        when FOR
          parse_for
        when DO
          parse_do
        when PROTECT
          parse_protect
        when REDO
          advance
          AST::Redo.new(**node_opts)
        when BREAK
          advance
          AST::Break.new(**node_opts)
        when CONTINUE
          advance
          AST::Continue.new(**node_opts)
        when RETRY
          advance
          AST::Retry.new(**node_opts)
        when RETURN
          parse_return
        when YIELD
          parse_yield
        else
          parse_assignment_or_expr
        end
      end

      # if expr2 then compexpr if_tail end
      def parse_if
        expect(IF)
        condition = parse_expr2
        skip_then
        then_body = parse_compexpr
        else_body = parse_if_tail
        expect(END_KW)
        accept_end_mark(IF)
        AST::If.new(condition: condition, then_body: then_body, else_body: else_body, **node_opts)
      end

      def skip_then
        skip_term
        accept(THEN)
        skip_term
      end

      def parse_if_tail
        case current_type
        when ELSIF
          advance
          condition = parse_expr2
          skip_then
          then_body = parse_compexpr
          else_body = parse_if_tail
          AST::If.new(condition: condition, then_body: then_body, else_body: else_body, **node_opts)
        when ELSE
          advance
          parse_compexpr
        else
          nil
        end
      end

      # unless expr2 then compexpr opt_else end
      def parse_unless
        expect(UNLESS)
        condition = parse_expr2
        skip_then
        then_body = parse_compexpr
        else_body = nil
        if accept(ELSE)
          else_body = parse_compexpr
        end
        expect(END_KW)
        accept_end_mark(UNLESS)
        AST::Unless.new(condition: condition, then_body: then_body, else_body: else_body, **node_opts)
      end

      # case expr2 [endline] cases end
      def parse_case
        expect(CASE)
        expr = parse_expr2
        skip_term
        whens = parse_cases
        expect(END_KW)
        accept_end_mark(CASE)
        AST::Case.new(expr: expr, whens: whens, **node_opts)
      end

      def parse_cases
        whens = []
        while current_type == WHEN
          advance
          conditions = parse_args
          skip_term
          body = parse_compexpr
          whens << AST::When.new(conditions: conditions, body: body, **node_opts)
        end
        if accept(ELSE)
          else_body = parse_compexpr
          whens << AST::When.new(conditions: nil, body: else_body, **node_opts)
        end
        whens
      end

      # while expr2 term compexpr end
      def parse_while
        expect(WHILE)
        condition = parse_expr2
        skip_term
        body = parse_compexpr
        expect(END_KW)
        accept_end_mark(WHILE)
        AST::While.new(condition: condition, body: body, **node_opts)
      end

      # until expr2 term compexpr end
      def parse_until
        expect(UNTIL)
        condition = parse_expr2
        skip_term
        body = parse_compexpr
        expect(END_KW)
        accept_end_mark(UNTIL)
        AST::Until.new(condition: condition, body: body, **node_opts)
      end

      # for lhs in expr2 term compexpr end
      def parse_for
        expect(FOR)
        variable = parse_lhs
        expect(IN)
        iterable = parse_expr2
        skip_term
        body = parse_compexpr
        expect(END_KW)
        accept_end_mark(FOR)
        AST::For.new(variable: variable, iterable: iterable, body: body, **node_opts)
      end

      # do expr2 opt_using compexpr end
      def parse_do
        expect(DO)
        expr = parse_expr2
        variable = nil
        if current_type == NEWLINE || current_type == SEMICOLON
          skip_term
        end
        if accept(USING)
          variable = parse_lhs
          skip_term
        end
        skip_term
        body = parse_compexpr
        expect(END_KW)
        accept_end_mark(DO)
        AST::Do.new(expr: expr, variable: variable, body: body, **node_opts)
      end

      # protect compexpr resque ensure end
      def parse_protect
        expect(PROTECT)
        skip_term
        body = parse_compexpr
        rescue_body = nil
        ensure_body = nil

        if accept(RESQUE)
          skip_term
          rescue_body = parse_compexpr
        end

        if accept(ENSURE)
          skip_term
          ensure_body = parse_compexpr
        end

        expect(END_KW)
        accept_end_mark(PROTECT)

        AST::Protect.new(body: body, rescue_body: rescue_body, ensure_body: ensure_body, **node_opts)
      end

      # return [expr2]
      def parse_return
        expect(RETURN)
        if !@in_method && @in_single == 0
          raise SyntaxError, "#{filename}:#{current_line}: return appeared outside of method"
        end
        value = nil
        unless at_term?
          value = parse_expr2
        end
        AST::Return.new(value: value, **node_opts)
      end

      # yield expr2
      def parse_yield
        expect(YIELD)
        value = parse_expr2
        AST::Yield.new(value: value, **node_opts)
      end

      # Assignment or expression
      def parse_assignment_or_expr
        # Parse left side
        left = parse_binary_expr

        # Check for assignment
        if accept(EQUALS)
          value = parse_expr2
          return make_assignment(left, value)
        elsif current_type == SELF_ASGN
          op = current_value
          advance
          value = parse_expr2
          return make_compound_assignment(left, op, value)
        end

        left
      end

      def make_assignment(left, value)
        case left
        when AST::LocalVar
          add_local_var(left.name)
          AST::LocalAssign.new(name: left.name, value: value, **node_opts)
        when AST::MethodVar
          # Assigning to a bare identifier makes it a local variable
          add_local_var(left.name)
          AST::LocalAssign.new(name: left.name, value: value, **node_opts)
        when AST::GlobalVar
          AST::GlobalAssign.new(name: left.name, value: value, **node_opts)
        when AST::InstanceVar
          AST::InstanceAssign.new(name: left.name, value: value, **node_opts)
        when AST::ConstVar
          AST::ConstAssign.new(name: left.name, value: value, **node_opts)
        when AST::Call
          # Array or attribute assignment
          if left.method_name == "[]"
            AST::Call.new(
              receiver: left.receiver,
              method_name: "[]=",
              arguments: left.arguments + [value],
              **node_opts
            )
          else
            AST::Call.new(
              receiver: left.receiver,
              method_name: "#{left.method_name}=",
              arguments: [value],
              **node_opts
            )
          end
        else
          raise SyntaxError, "#{filename}:#{current_line}: invalid assignment target"
        end
      end

      def make_compound_assignment(left, op, value)
        # x += y becomes x = x + y
        # First, create the operation
        op_name = operator_to_method(op)
        right = AST::Call.new(
          receiver: left,
          method_name: op_name,
          arguments: [value],
          **node_opts
        )
        make_assignment(left, right)
      end

      def operator_to_method(op)
        case op
        when PLUS then "+"
        when MINUS then "-"
        when STAR then "*"
        when SLASH then "/"
        when PERCENT then "%"
        when POW then "**"
        when PIPE then "|"
        when CARET then "^"
        when AMPERSAND then "&"
        when LSHFT then "<<"
        when RSHFT then ">>"
        else op.to_s
        end
      end

      # Binary expressions with precedence
      def parse_binary_expr
        parse_or_expr
      end

      def parse_or_expr
        left = parse_and_expr
        while accept(OR)
          right = parse_and_expr
          left = AST::Or.new(left: left, right: right, **node_opts)
        end
        left
      end

      def parse_and_expr
        left = parse_not_expr
        while accept(AND)
          right = parse_not_expr
          left = AST::And.new(left: left, right: right, **node_opts)
        end
        left
      end

      def parse_not_expr
        if accept(BANG)
          operand = parse_not_expr
          AST::Call.new(receiver: operand, method_name: "!", arguments: [], **node_opts)
        else
          parse_equality_expr
        end
      end

      def parse_equality_expr
        left = parse_comparison_expr
        while (op = accept_any(EQ, NEQ, MATCH, NMATCH, CMP))
          right = parse_comparison_expr
          left = AST::Call.new(receiver: left, method_name: op.value, arguments: [right], **node_opts)
        end
        left
      end

      def parse_comparison_expr
        left = parse_bitwise_or_expr
        while (op = accept_any(LT, LEQ, GT, GEQ))
          right = parse_bitwise_or_expr
          method = case op.type
                   when LT then "<"
                   when LEQ then "<="
                   when GT then ">"
                   when GEQ then ">="
                   end
          left = AST::Call.new(receiver: left, method_name: method, arguments: [right], **node_opts)
        end
        left
      end

      def parse_bitwise_or_expr
        left = parse_bitwise_xor_expr
        while (op = accept_any(PIPE, CARET))
          right = parse_bitwise_xor_expr
          method = op.type == PIPE ? "|" : "^"
          left = AST::Call.new(receiver: left, method_name: method, arguments: [right], **node_opts)
        end
        left
      end

      def parse_bitwise_xor_expr
        left = parse_bitwise_and_expr
        while accept(AMPERSAND)
          right = parse_bitwise_and_expr
          left = AST::Call.new(receiver: left, method_name: "&", arguments: [right], **node_opts)
        end
        left
      end

      def parse_bitwise_and_expr
        left = parse_shift_expr
        left
      end

      def parse_shift_expr
        left = parse_additive_expr
        while (op = accept_any(LSHFT, RSHFT))
          right = parse_additive_expr
          method = op.type == LSHFT ? "<<" : ">>"
          left = AST::Call.new(receiver: left, method_name: method, arguments: [right], **node_opts)
        end
        left
      end

      def parse_additive_expr
        left = parse_multiplicative_expr
        while (op = accept_any(PLUS, MINUS))
          right = parse_multiplicative_expr
          method = op.type == PLUS ? "+" : "-"
          left = AST::Call.new(receiver: left, method_name: method, arguments: [right], **node_opts)
        end
        left
      end

      def parse_multiplicative_expr
        left = parse_power_expr
        while (op = accept_any(STAR, SLASH, PERCENT))
          right = parse_power_expr
          method = case op.type
                   when STAR then "*"
                   when SLASH then "/"
                   when PERCENT then "%"
                   end
          left = AST::Call.new(receiver: left, method_name: method, arguments: [right], **node_opts)
        end
        left
      end

      def parse_power_expr
        left = parse_unary_expr
        if accept(POW)
          right = parse_power_expr  # Right associative
          left = AST::Call.new(receiver: left, method_name: "**", arguments: [right], **node_opts)
        end
        left
      end

      def parse_unary_expr
        if accept(PLUS)
          operand = parse_unary_expr
          AST::Call.new(receiver: operand, method_name: "+@", arguments: [], **node_opts)
        elsif accept(MINUS)
          operand = parse_unary_expr
          AST::Call.new(receiver: operand, method_name: "-@", arguments: [], **node_opts)
        elsif accept(TILDE)
          operand = parse_unary_expr
          AST::Call.new(receiver: operand, method_name: "~", arguments: [], **node_opts)
        else
          parse_range_expr
        end
      end

      def parse_range_expr
        left = parse_colon2_expr
        if accept(DOT2)
          right = parse_colon2_expr
          AST::Call.new(receiver: left, method_name: "..", arguments: [right], **node_opts)
        elsif accept(DOT3)
          right = parse_colon2_expr
          AST::FlipFlop.new(begin_expr: left, end_expr: right, **node_opts)
        else
          left
        end
      end

      def parse_colon2_expr
        left = parse_postfix_expr
        while accept(COLON2)
          right = parse_postfix_expr
          left = AST::Call.new(receiver: left, method_name: "::", arguments: [right], **node_opts)
        end
        left
      end

      # Primary expressions with postfix operators
      def parse_postfix_expr
        left = parse_primary

        loop do
          if accept(DOT)
            # Method call
            name = expect(IDENTIFIER).value
            if accept(LPAREN)
              args = parse_call_args
              expect(RPAREN)
              left = AST::Call.new(receiver: left, method_name: name, arguments: args, **node_opts)
            else
              left = AST::Call.new(receiver: left, method_name: name, arguments: [], **node_opts)
            end
          elsif accept(LBRACKET)
            # Array access
            args = parse_args
            expect(RBRACKET)
            left = AST::Call.new(receiver: left, method_name: "[]", arguments: args, **node_opts)
          else
            break
          end
        end

        left
      end

      # Primary expressions
      def parse_primary
        case current_type
        when IDENTIFIER
          parse_identifier_or_call
        when IVAR
          name = current_value
          advance
          if accept(LPAREN)
            # Instance method call like @private()
            args = parse_call_args
            expect(RPAREN)
            AST::Call.new(receiver: nil, method_name: name, arguments: args, **node_opts)
          else
            AST::InstanceVar.new(name: name, **node_opts)
          end
        when GVAR
          name = current_value
          advance
          AST::GlobalVar.new(name: name, **node_opts)
        when CONSTANT
          name = current_value
          advance
          AST::ConstVar.new(name: name, **node_opts)
        when SELF
          advance
          AST::Self.new(**node_opts)
        when NIL
          advance
          AST::Nil.new(**node_opts)
        when INTEGER, FLOAT
          value = current_value
          advance
          AST::Literal.new(value: value, **node_opts)
        when STRING
          value = current_value
          advance
          AST::StringLit.new(value: value, **node_opts)
        when REGEXP
          value = current_value
          advance
          AST::Literal.new(value: [:regexp, value], **node_opts)
        when BACKSLASH
          # Symbol: \name
          advance
          name = parse_symbol_name
          AST::Literal.new(value: [:symbol, name], **node_opts)
        when SLASH
          # Regexp: /pattern/
          advance  # consume /
          # The lexer should have put us in regexp mode
          value = expect(REGEXP).value
          AST::Literal.new(value: [:regexp, value], **node_opts)
        when LPAREN
          advance
          if current_type == RPAREN
            advance
            AST::Nil.new(**node_opts)
          else
            expr = parse_compexpr
            expect(RPAREN)
            expr
          end
        when LBRACKET
          parse_array_literal
        when LBRACE
          parse_hash_literal
        when SUPER
          parse_super
        else
          raise SyntaxError, "#{filename}:#{current_line}: unexpected token #{current_type}"
        end
      end

      def parse_identifier_or_call
        name = current_value
        advance

        if accept(LPAREN)
          # Method call with parentheses
          args = parse_call_args
          expect(RPAREN)
          AST::Call.new(receiver: nil, method_name: name, arguments: args, **node_opts)
        elsif local_var?(name)
          AST::LocalVar.new(name: name, **node_opts)
        else
          # In Ruby 0.49, bare identifiers that aren't known locals
          # are treated as method calls without parens (MVAR)
          AST::MethodVar.new(name: name, **node_opts)
        end
      end

      def parse_symbol_name
        case current_type
        when IDENTIFIER, IVAR, GVAR, CONSTANT
          name = current_value
          advance
          name
        else
          parse_fname
        end
      end

      def parse_array_literal
        expect(LBRACKET)
        if current_type == RBRACKET
          advance
          return AST::EmptyArray.new(**node_opts)
        end
        elements = parse_args
        expect(RBRACKET)
        AST::ArrayLit.new(elements: elements, **node_opts)
      end

      def parse_hash_literal
        expect(LBRACE)
        pairs = []
        unless current_type == RBRACE
          pairs = parse_assocs
        end
        expect(RBRACE)
        AST::HashLit.new(pairs: pairs, **node_opts)
      end

      def parse_assocs
        pairs = []
        key = parse_expr2
        expect(ASSOC)
        value = parse_expr2
        pairs << [key, value]

        while accept(COMMA)
          break if current_type == RBRACE
          key = parse_expr2
          expect(ASSOC)
          value = parse_expr2
          pairs << [key, value]
        end

        pairs
      end

      def parse_super
        expect(SUPER)
        if !@in_method && @in_single == 0
          raise SyntaxError, "#{filename}:#{current_line}: super called outside of method"
        end
        if accept(LPAREN)
          args = parse_call_args
          expect(RPAREN)
          AST::Super.new(arguments: args, **node_opts)
        else
          AST::ZSuper.new(**node_opts)
        end
      end

      # Parse call arguments (handles splat)
      def parse_call_args
        return [] if current_type == RPAREN

        if accept(STAR)
          # Splat only
          expr = parse_exprs
          return [[:splat, expr]]
        end

        args = parse_args
        if accept(COMMA) && accept(STAR)
          # args, *splat
          expr = parse_exprs
          args << [:splat, expr]
        end
        args
      end

      # Parse comma-separated arguments
      def parse_args
        args = []
        args << parse_expr2
        while accept(COMMA)
          break if [RPAREN, RBRACKET].include?(current_type)
          args << parse_expr2
        end
        args
      end
    end
  end
end
