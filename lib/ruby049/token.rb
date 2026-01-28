# frozen_string_literal: true

module Ruby049
  # Token types matching Ruby 0.49's lexer
  module TokenType
    # Keywords
    CLASS     = :CLASS
    MODULE    = :MODULE
    DEF       = :DEF
    FUNC      = :FUNC      # def func name - defines a "function" (removed in 0.50)
    UNDEF     = :UNDEF
    INCLUDE   = :INCLUDE
    IF        = :IF
    THEN      = :THEN
    ELSIF     = :ELSIF
    ELSE      = :ELSE
    CASE      = :CASE
    WHEN      = :WHEN
    UNLESS    = :UNLESS
    UNTIL     = :UNTIL
    WHILE     = :WHILE
    FOR       = :FOR
    IN        = :IN
    DO        = :DO        # Block syntax: do expr using var; body end
    USING     = :USING
    PROTECT   = :PROTECT   # Exception handling (like begin/rescue/ensure)
    RESQUE    = :RESQUE    # Note: spelled "resque" not "rescue" in 0.49!
    ENSURE    = :ENSURE
    END_KW    = :END       # Renamed to avoid Ruby keyword conflict
    REDO      = :REDO
    BREAK     = :BREAK
    CONTINUE  = :CONTINUE  # Like modern Ruby's "next"
    RETURN    = :RETURN
    YIELD     = :YIELD
    SUPER     = :SUPER
    RETRY     = :RETRY
    SELF      = :SELF
    NIL       = :NIL

    # Identifiers and literals
    IDENTIFIER = :IDENTIFIER  # local variable or method name
    GVAR       = :GVAR        # $name - global variable
    IVAR       = :IVAR        # @name - instance variable
    CONSTANT   = :CONSTANT    # %Name - constant (note: % prefix, not uppercase!)
    INTEGER    = :INTEGER
    FLOAT      = :FLOAT
    STRING     = :STRING
    REGEXP     = :REGEXP

    # Operators
    UPLUS     = :UPLUS      # unary +
    UMINUS    = :UMINUS     # unary -
    POW       = :POW        # **
    CMP       = :CMP        # <=>
    EQ        = :EQ         # ==
    NEQ       = :NEQ        # != or <>
    GEQ       = :GEQ        # >=
    LEQ       = :LEQ        # <=
    AND       = :AND        # &&
    OR        = :OR         # ||
    MATCH     = :MATCH      # =~
    NMATCH    = :NMATCH     # !~
    DOT2      = :DOT2       # .. (range, also definable as method!)
    DOT3      = :DOT3       # ... (flip-flop operator)
    AREF      = :AREF       # []
    ASET      = :ASET       # []=
    LSHFT     = :LSHFT      # <<
    RSHFT     = :RSHFT      # >>
    COLON2    = :COLON2     # :: (keyword args syntax, also definable!)
    SELF_ASGN = :SELF_ASGN  # +=, -=, etc.
    ASSOC     = :ASSOC      # =>

    # Single character tokens
    PLUS      = :PLUS       # +
    MINUS     = :MINUS      # -
    STAR      = :STAR       # *
    SLASH     = :SLASH      # /
    PERCENT   = :PERCENT    # %
    PIPE      = :PIPE       # |
    CARET     = :CARET      # ^
    AMPERSAND = :AMPERSAND  # &
    BANG      = :BANG       # !
    TILDE     = :TILDE      # ~
    LT        = :LT         # <
    GT        = :GT         # >
    LPAREN    = :LPAREN     # (
    RPAREN    = :RPAREN     # )
    LBRACKET  = :LBRACKET   # [
    RBRACKET  = :RBRACKET   # ]
    LBRACE    = :LBRACE     # {
    RBRACE    = :RBRACE     # }
    COMMA     = :COMMA      # ,
    DOT       = :DOT        # .
    COLON     = :COLON      # :
    SEMICOLON = :SEMICOLON  # ;
    NEWLINE   = :NEWLINE    # \n (significant in Ruby!)
    BACKSLASH = :BACKSLASH  # \ (symbol prefix)
    QUESTION  = :QUESTION   # ?
    AT        = :AT         # @
    DOLLAR    = :DOLLAR     # $
    EQUALS    = :EQUALS     # =

    # Special
    EOF       = :EOF
  end

  class Token
    attr_reader :type, :value, :line, :column, :filename

    def initialize(type, value, line, column, filename = "(eval)")
      @type = type
      @value = value
      @line = line
      @column = column
      @filename = filename
    end

    def to_s
      "Token(#{@type}, #{@value.inspect}, #{@line}:#{@column})"
    end

    def inspect
      to_s
    end

    # Helper for operator tokens
    def operator?
      [
        TokenType::PLUS, TokenType::MINUS, TokenType::STAR, TokenType::SLASH,
        TokenType::PERCENT, TokenType::POW, TokenType::PIPE, TokenType::CARET,
        TokenType::AMPERSAND, TokenType::BANG, TokenType::TILDE,
        TokenType::LT, TokenType::GT, TokenType::LEQ, TokenType::GEQ,
        TokenType::EQ, TokenType::NEQ, TokenType::CMP, TokenType::MATCH,
        TokenType::NMATCH, TokenType::LSHFT, TokenType::RSHFT,
        TokenType::DOT2, TokenType::COLON2, TokenType::AREF, TokenType::ASET,
        TokenType::UPLUS, TokenType::UMINUS
      ].include?(@type)
    end
  end
end
