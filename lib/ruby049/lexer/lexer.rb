# frozen_string_literal: true

module Ruby049
  module Lexer
    # Hand-written lexer for Ruby 0.49
    # Faithfully recreates the original yylex() behavior
    class Lexer
      include TokenType

      # Keywords in Ruby 0.49 (note some differences from modern Ruby!)
      KEYWORDS = {
        "__END__"  => nil,      # Special: stops parsing
        "break"    => BREAK,
        "case"     => CASE,
        "class"    => CLASS,
        "continue" => CONTINUE, # Modern Ruby calls this "next"
        "def"      => DEF,
        "do"       => DO,
        "else"     => ELSE,
        "elsif"    => ELSIF,
        "end"      => END_KW,
        "ensure"   => ENSURE,
        "for"      => FOR,
        "func"     => FUNC,     # Removed in Ruby 0.50
        "if"       => IF,
        "in"       => IN,
        "include"  => INCLUDE,
        "module"   => MODULE,
        "nil"      => NIL,
        "protect"  => PROTECT,  # Modern Ruby calls this "begin"
        "redo"     => REDO,
        "resque"   => RESQUE,   # Note spelling! Modern Ruby: "rescue"
        "retry"    => RETRY,
        "return"   => RETURN,
        "self"     => SELF,
        "super"    => SUPER,
        "then"     => THEN,
        "undef"    => UNDEF,
        "unless"   => UNLESS,
        "until"    => UNTIL,
        "using"    => USING,
        "when"     => WHEN,
        "while"    => WHILE,
        "yield"    => YIELD,
      }.freeze

      # Lexer states
      KEEP_STATE = 0  # Don't change lex_state
      EXPR_BEG   = 1  # Ignore newline, +/- is a sign
      EXPR_MID   = 2  # Newline significant, +/- is a sign
      EXPR_END   = 3  # +/- is operator, newline significant

      # Keyword states (which state to transition to after keyword)
      KEYWORD_STATES = {
        "__END__"  => KEEP_STATE,
        "break"    => EXPR_END,
        "case"     => KEEP_STATE,
        "class"    => KEEP_STATE,
        "continue" => EXPR_END,
        "def"      => KEEP_STATE,
        "do"       => KEEP_STATE,
        "else"     => EXPR_BEG,
        "elsif"    => EXPR_BEG,
        "end"      => EXPR_END,
        "ensure"   => EXPR_BEG,
        "for"      => KEEP_STATE,
        "func"     => KEEP_STATE,
        "if"       => KEEP_STATE,
        "in"       => EXPR_BEG,
        "include"  => EXPR_BEG,
        "module"   => KEEP_STATE,
        "nil"      => EXPR_END,
        "protect"  => KEEP_STATE,
        "redo"     => EXPR_END,
        "resque"   => EXPR_BEG,
        "retry"    => EXPR_END,
        "return"   => EXPR_MID,
        "self"     => EXPR_END,
        "super"    => EXPR_END,
        "then"     => EXPR_BEG,
        "undef"    => EXPR_BEG,
        "unless"   => EXPR_BEG,
        "until"    => EXPR_BEG,
        "using"    => KEEP_STATE,
        "when"     => EXPR_BEG,
        "while"    => KEEP_STATE,
        "yield"    => EXPR_BEG,
      }.freeze

      attr_reader :filename, :line, :column

      def initialize(source, filename = "(eval)")
        @source = source
        @filename = filename
        @pos = 0
        @line = 1
        @column = 1
        @lex_state = EXPR_BEG
        @in_regexp = false
        @token_buffer = []
      end

      def next_token
        return @token_buffer.shift unless @token_buffer.empty?

        # Handle regexp mode (after seeing '/')
        if @in_regexp
          return scan_regexp
        end

        loop do
          return make_token(EOF, nil) if eof?

          c = current_char

          case c
          when "\0", "\004", "\032"
            # End of script
            return make_token(EOF, nil)

          when ' ', "\t", "\f", "\r"
            advance
            next

          when '#'
            # Comment - skip to end of line
            skip_comment
            next

          when "\n"
            advance
            @line += 1
            @column = 1
            if @lex_state == EXPR_BEG
              next
            else
              @lex_state = EXPR_BEG
              return make_token(NEWLINE, "\n")
            end

          when '*'
            return scan_star

          when '!'
            return scan_bang

          when '='
            return scan_equals

          when '<'
            return scan_less_than

          when '>'
            return scan_greater_than

          when '"'
            return scan_double_quoted_string

          when "'"
            return scan_single_quoted_string

          when '?'
            return scan_char_literal

          when '&'
            return scan_ampersand

          when '|'
            return scan_pipe

          when '+'
            return scan_plus

          when '-'
            return scan_minus

          when '.'
            return scan_dot

          when '0'..'9'
            return scan_number

          when ']', '}', ')'
            @lex_state = EXPR_END
            advance
            return make_token(char_to_token_type(c), c)

          when ':'
            return scan_colon

          when '/'
            return scan_slash

          when '^'
            return scan_caret

          when ',', ';', '`', '[', '(', '{', '~'
            @lex_state = EXPR_BEG
            advance
            return make_token(char_to_token_type(c), c)

          when '\\'
            return scan_backslash

          when '%'
            return scan_percent

          when '$'
            return scan_global_var

          when '@'
            return scan_instance_var

          else
            if identifier_start?(c)
              return scan_identifier
            else
              raise SyntaxError, "#{@filename}:#{@line}: Invalid char '#{c}' in expression"
            end
          end
        end
      end

      # Peek at the next token without consuming it
      def peek_token
        token = next_token
        @token_buffer.unshift(token)
        token
      end

      private

      def current_char
        @source[@pos]
      end

      def peek_char(offset = 1)
        @source[@pos + offset]
      end

      def advance
        @column += 1
        @pos += 1
        current_char
      end

      def eof?
        @pos >= @source.length
      end

      def make_token(type, value)
        Token.new(type, value, @line, @column, @filename)
      end

      def char_to_token_type(c)
        case c
        when '+' then PLUS
        when '-' then MINUS
        when '*' then STAR
        when '/' then SLASH
        when '%' then PERCENT
        when '|' then PIPE
        when '^' then CARET
        when '&' then AMPERSAND
        when '!' then BANG
        when '~' then TILDE
        when '<' then LT
        when '>' then GT
        when '(' then LPAREN
        when ')' then RPAREN
        when '[' then LBRACKET
        when ']' then RBRACKET
        when '{' then LBRACE
        when '}' then RBRACE
        when ',' then COMMA
        when '.' then DOT
        when ':' then COLON
        when ';' then SEMICOLON
        when '\\' then BACKSLASH
        when '?' then QUESTION
        when '@' then AT
        when '$' then DOLLAR
        when '=' then EQUALS
        end
      end

      def identifier_start?(c)
        c && (c =~ /[a-zA-Z_]/ || multibyte_char?(c))
      end

      def identifier_char?(c)
        c && (c =~ /[a-zA-Z0-9_]/ || multibyte_char?(c))
      end

      def multibyte_char?(c)
        c && c.ord > 127
      end

      def skip_comment
        advance # Skip #
        while !eof? && current_char != "\n"
          advance
        end
      end

      def scan_star
        @lex_state = EXPR_BEG
        advance # *
        if current_char == '*'
          advance # **
          if current_char == '='
            advance
            return make_token(SELF_ASGN, POW)
          end
          return make_token(POW, "**")
        elsif current_char == '='
          advance
          return make_token(SELF_ASGN, STAR)
        end
        make_token(STAR, "*")
      end

      def scan_bang
        @lex_state = EXPR_BEG
        advance # !
        if current_char == '='
          advance
          return make_token(NEQ, "!=")
        elsif current_char == '~'
          advance
          return make_token(NMATCH, "!~")
        end
        make_token(BANG, "!")
      end

      def scan_equals
        @lex_state = EXPR_BEG
        advance # =
        if current_char == '='
          advance
          return make_token(EQ, "==")
        elsif current_char == '~'
          advance
          return make_token(MATCH, "=~")
        elsif current_char == '>'
          advance
          return make_token(ASSOC, "=>")
        end
        make_token(EQUALS, "=")
      end

      def scan_less_than
        @lex_state = EXPR_BEG
        advance # <
        if current_char == '='
          advance
          if current_char == '>'
            advance
            return make_token(CMP, "<=>")
          end
          return make_token(LEQ, "<=")
        elsif current_char == '<'
          advance
          if current_char == '='
            advance
            return make_token(SELF_ASGN, LSHFT)
          end
          return make_token(LSHFT, "<<")
        end
        make_token(LT, "<")
      end

      def scan_greater_than
        @lex_state = EXPR_BEG
        advance # >
        if current_char == '='
          advance
          return make_token(GEQ, ">=")
        elsif current_char == '>'
          advance
          if current_char == '='
            advance
            return make_token(SELF_ASGN, RSHFT)
          end
          return make_token(RSHFT, ">>")
        end
        make_token(GT, ">")
      end

      def scan_double_quoted_string
        start_line = @line
        advance # "
        str = +""
        while !eof? && current_char != '"'
          c = current_char
          if multibyte_char?(c)
            str << c
            advance
            str << current_char if current_char
            advance
          elsif c == "\n"
            @line += 1
            @column = 0
            str << c
            advance
          elsif c == '\\'
            advance
            escaped = current_char
            case escaped
            when "\n"
              @line += 1
              @column = 0
            when '"'
              str << '"'
            when 'n'
              str << "\n"
            when 't'
              str << "\t"
            when 'r'
              str << "\r"
            when 'f'
              str << "\f"
            when 'v'
              str << "\v"
            when 'a'
              str << "\a"
            when 'e'
              str << "\e"
            when 'b'
              str << "\b"
            when '\\'
              str << '\\'
            when '0'..'7'
              str << scan_octal_escape
              next
            when 'x'
              advance
              str << scan_hex_escape
              next
            else
              str << c
              str << escaped if escaped
            end
            advance
          else
            str << c
            advance
          end
        end
        raise SyntaxError, "#{@filename}:#{start_line}: unterminated string meets end of file" if eof?
        advance # "
        @lex_state = EXPR_END
        make_token(STRING, str)
      end

      def scan_single_quoted_string
        start_line = @line
        advance # '
        str = +""
        while !eof? && current_char != "'"
          c = current_char
          if multibyte_char?(c)
            str << c
            advance
            str << current_char if current_char
            advance
          elsif c == "\n"
            @line += 1
            @column = 0
            str << c
            advance
          elsif c == '\\'
            advance
            escaped = current_char
            case escaped
            when "\n"
              @line += 1
              @column = 0
            when "'"
              str << "'"
            when '\\'
              str << '\\'
            else
              str << '\\'
              str << escaped if escaped
            end
            advance
          else
            str << c
            advance
          end
        end
        raise SyntaxError, "#{@filename}:#{start_line}: unterminated string meets end of file" if eof?
        advance # '
        @lex_state = EXPR_END
        make_token(STRING, str)
      end

      def scan_char_literal
        advance # ?
        if current_char == '\\'
          advance
          c = read_escape_char
        else
          c = current_char&.ord || 0
          advance
        end
        @lex_state = EXPR_END
        make_token(INTEGER, c & 0xff)
      end

      def read_escape_char
        case current_char
        when 'n'
          advance
          "\n".ord
        when 't'
          advance
          "\t".ord
        when 'r'
          advance
          "\r".ord
        when 'f'
          advance
          "\f".ord
        when 'v'
          advance
          "\v".ord
        when 'a'
          advance
          "\a".ord
        when 'e'
          advance
          "\e".ord
        when 'b'
          advance
          "\b".ord
        when '\\'
          advance
          "\\".ord
        when '0'..'7'
          scan_octal_escape.ord
        when 'x'
          advance
          scan_hex_escape.ord
        else
          c = current_char&.ord || 0
          advance
          c
        end
      end

      def scan_octal_escape
        value = 0
        3.times do
          break unless current_char && current_char >= '0' && current_char <= '7'
          value = value * 8 + (current_char.ord - '0'.ord)
          advance
        end
        (value & 0xff).chr
      end

      def scan_hex_escape
        value = 0
        2.times do
          c = current_char
          break unless c
          if c >= '0' && c <= '9'
            value = value * 16 + (c.ord - '0'.ord)
          elsif c >= 'a' && c <= 'f'
            value = value * 16 + (c.ord - 'a'.ord + 10)
          elsif c >= 'A' && c <= 'F'
            value = value * 16 + (c.ord - 'A'.ord + 10)
          else
            break
          end
          advance
        end
        (value & 0xff).chr
      end

      def scan_ampersand
        @lex_state = EXPR_BEG
        advance # &
        if current_char == '&'
          advance
          return make_token(AND, "&&")
        elsif current_char == '='
          advance
          return make_token(SELF_ASGN, AMPERSAND)
        end
        make_token(AMPERSAND, "&")
      end

      def scan_pipe
        @lex_state = EXPR_BEG
        advance # |
        if current_char == '|'
          advance
          return make_token(OR, "||")
        elsif current_char == '='
          advance
          return make_token(SELF_ASGN, PIPE)
        end
        make_token(PIPE, "|")
      end

      def scan_plus
        if @lex_state == EXPR_BEG || @lex_state == EXPR_MID
          c = peek_char
          if c && c >= '0' && c <= '9'
            advance
            return scan_number
          end
        end
        @lex_state = EXPR_BEG
        advance # +
        if current_char == '='
          advance
          return make_token(SELF_ASGN, PLUS)
        end
        make_token(PLUS, "+")
      end

      def scan_minus
        if @lex_state == EXPR_BEG || @lex_state == EXPR_MID
          c = peek_char
          if c && c >= '0' && c <= '9'
            advance
            return scan_number(negative: true)
          end
        end
        @lex_state = EXPR_BEG
        advance # -
        if current_char == '='
          advance
          return make_token(SELF_ASGN, MINUS)
        end
        make_token(MINUS, "-")
      end

      def scan_dot
        advance # .
        if current_char == '.'
          advance
          if current_char == '.'
            advance
            return make_token(DOT3, "...")
          end
          @lex_state = EXPR_BEG
          return make_token(DOT2, "..")
        end
        if current_char && current_char >= '0' && current_char <= '9'
          # This shouldn't happen in normal code, but handle .5 etc
          return scan_number(after_dot: true)
        end
        @lex_state = EXPR_BEG
        make_token(DOT, ".")
      end

      def scan_number(negative: false, after_dot: false)
        @lex_state = EXPR_END
        str = +""  # Mutable string
        str << "-" if negative

        if after_dot
          str << "0."
        elsif current_char == '0'
          advance
          if current_char == 'x' || current_char == 'X'
            # Hexadecimal
            advance
            hex = +""
            while current_char && current_char =~ /[0-9a-fA-F]/
              hex << current_char
              advance
            end
            return make_token(INTEGER, hex.to_i(16) * (negative ? -1 : 1))
          elsif current_char && current_char >= '0' && current_char <= '9'
            # Octal
            oct = +""
            while current_char && current_char >= '0' && current_char <= '7'
              oct << current_char
              advance
            end
            return make_token(INTEGER, oct.to_i(8) * (negative ? -1 : 1))
          else
            str << "0"
          end
        end

        is_float = false
        seen_dot = after_dot
        seen_e = false

        loop do
          c = current_char
          case c
          when '0'..'9'
            str << c
            advance
          when '.'
            break if seen_dot
            nc = peek_char
            if nc && nc >= '0' && nc <= '9'
              str << c
              advance
              str << current_char
              advance
              is_float = true
              seen_dot = true
            else
              break
            end
          when 'e', 'E'
            break if seen_e
            str << c
            advance
            seen_e = true
            is_float = true
            if current_char == '-' || current_char == '+'
              str << current_char
              advance
            end
          when '_'
            # Underscores in numbers are ignored
            advance
          else
            break
          end
        end

        if is_float
          make_token(FLOAT, str.to_f)
        else
          make_token(INTEGER, str.to_i)
        end
      end

      def scan_colon
        @lex_state = EXPR_BEG
        advance # :
        if current_char == ':'
          advance
          return make_token(COLON2, "::")
        end
        make_token(COLON, ":")
      end

      def scan_slash
        # Only start regexp if at beginning of expression
        # Otherwise it's division
        if @lex_state == EXPR_BEG || @lex_state == EXPR_MID
          @in_regexp = true
        end
        @lex_state = EXPR_BEG
        advance # /
        if current_char == '='
          advance
          @in_regexp = false
          return make_token(SELF_ASGN, SLASH)
        end
        make_token(SLASH, "/")
      end

      def scan_regexp
        @in_regexp = false
        start_line = @line
        str = +""
        in_bracket = false

        while !eof?
          c = current_char
          case c
          when '['
            in_bracket = true
            str << c
            advance
          when ']'
            in_bracket = false
            str << c
            advance
          when '\\'
            advance
            if eof?
              raise SyntaxError, "#{@filename}:#{start_line}: unterminated regexp meets end of file"
            elsif current_char == "\n"
              @line += 1
              @column = 0
              advance
            elsif in_bracket && current_char == 'b'
              str << "\b"
              advance
            else
              str << '\\'
              str << current_char
              advance
            end
          when '/'
            break unless in_bracket
            str << c
            advance
          when "\n"
            raise SyntaxError, "#{@filename}:#{start_line}: unterminated regexp"
          else
            if multibyte_char?(c)
              str << c
              advance
              str << current_char if current_char
            else
              str << c
            end
            advance
          end
        end

        raise SyntaxError, "#{@filename}:#{start_line}: unterminated regexp" if eof?
        advance # /
        @lex_state = EXPR_END
        make_token(REGEXP, str)
      end

      def scan_caret
        @lex_state = EXPR_BEG
        advance # ^
        if current_char == '='
          advance
          return make_token(SELF_ASGN, CARET)
        end
        make_token(CARET, "^")
      end

      def scan_backslash
        advance # \
        c = current_char
        if c == "\n"
          # Line continuation
          @line += 1
          @column = 0
          advance
          return next_token
        end
        @lex_state = EXPR_BEG
        make_token(BACKSLASH, "\\")
      end

      def scan_percent
        # In Ruby 0.49, % at beginning of expression starts a constant
        if @lex_state == EXPR_BEG || @lex_state == EXPR_MID
          nc = peek_char
          if nc && nc =~ /[a-zA-Z0-9_]/
            return scan_constant
          end
        end
        @lex_state = EXPR_BEG
        advance # %
        if current_char == '='
          advance
          return make_token(SELF_ASGN, PERCENT)
        end
        make_token(PERCENT, "%")
      end

      def scan_constant
        advance # %
        name = +"%"
        while identifier_char?(current_char)
          name << current_char
          if multibyte_char?(current_char)
            advance
            name << current_char if current_char
          end
          advance
        end
        @lex_state = EXPR_END
        make_token(CONSTANT, name)
      end

      def scan_global_var
        advance # $
        name = +"$"
        c = current_char

        # Special single-char globals
        if c && "*$?!@/\\,._&~=;".include?(c)
          name << c
          advance
          @lex_state = EXPR_END
          return make_token(GVAR, name)
        end

        if c && identifier_char?(c)
          while identifier_char?(current_char)
            name << current_char
            if multibyte_char?(current_char)
              advance
              name << current_char if current_char
            end
            advance
          end
        end
        @lex_state = EXPR_END
        make_token(GVAR, name)
      end

      def scan_instance_var
        advance # @
        c = current_char
        unless identifier_char?(c)
          return make_token(AT, "@")
        end
        name = +"@"
        while identifier_char?(current_char)
          name << current_char
          if multibyte_char?(current_char)
            advance
            name << current_char if current_char
          end
          advance
        end
        @lex_state = EXPR_END
        make_token(IVAR, name)
      end

      def scan_identifier
        name = +""
        while identifier_char?(current_char)
          name << current_char
          if multibyte_char?(current_char)
            advance
            name << current_char if current_char
          end
          advance
        end

        # Check for keywords
        if KEYWORDS.key?(name)
          token_type = KEYWORDS[name]
          return make_token(EOF, nil) if token_type.nil? # __END__

          kw_state = KEYWORD_STATES[name]
          @lex_state = kw_state unless kw_state == KEEP_STATE
          return make_token(token_type, name)
        end

        @lex_state = EXPR_END
        make_token(IDENTIFIER, name)
      end
    end
  end
end
