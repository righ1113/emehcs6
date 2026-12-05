# frozen_string_literal: true
# rbs_inline: enabled

# @rbs!
#   type expr =
#      EmehcsConst::I    |
#      EmehcsConst::B    |
#      EmehcsConst::SepF |
#      EmehcsConst::SepV |
#      EmehcsConst::S    |
#      EmehcsConst::Op1  |
#      EmehcsConst::Op2  |
#      EmehcsConst::LD   |
#      EmehcsConst::L    |
#      EmehcsConst::Closure

# EmehcsConst モジュール
module EmehcsConst
   I    = Struct.new(:val)
   B    = Struct.new(:val)
   SepF = Struct.new(:val)
   SepV = Struct.new(:val, :mode)
   S    = Struct.new(:val)
   Op1  = Struct.new(:val)
   Op2  = Struct.new(:val)
   LD   = Struct.new(:val)
   L    = Struct.new(:val)
   # Lexical environment frame.
   class Environment
      attr_reader :parent   #: Environment?
      attr_reader :bindings #: Hash[String, Array[expr]]

      # @rbs (?Environment parent) -> void
      def initialize(parent = nil)
         @parent   = parent
         @bindings = Hash.new { |hash, name| hash[name] = [] }
      end
   end

   # Function body with its defining environment.
   class Closure
      attr_reader :val #: Array[expr]
      attr_reader :env #: Environment

      # @rbs (Array[expr], Environment) -> void
      def initialize(val, env)
         @val = val
         @env = env
      end
   end

   READLINE_HIST_FILE = './data/.readline_history'
   PRELUDE_FILE       = './data/prelude.eme'
   EMEHCS_VERSION     = 'emehcs(Ruby) version 0.4.0'
   PRIM_FUNC_TBL = {
      '+'      => [:prim_func_p, 0],
      '-'      => [:prim_func_p, 1],
      '<'      => [:prim_func_p, 2],
      '=='     => [:prim_func_p, 3],
      'or'     => [:prim_func_p, 4],
      '&&'     => [:prim_func_p, 5],
      '!='     => [:prim_func_p, 6],
      'mod'    => [:prim_func_p, 7],
      '?'      => [:prim_func_if,      99_999],
      'cond'   => [:prim_func_cond,    99_999],
      'cons'   => [:prim_func_cons,    99_999],
      'len'    => [:prim_func_len,     99_999],
      'len+s'  => [:prim_func_len_str, 99_999],
      'car'    => [:prim_func_car,     99_999],
      'cdr'    => [:prim_func_cdr,     99_999],
      '2up'    => [:prim_func_2up,     99_999],
      'sample' => [:prim_func_sample,  99_999],
      '!!'     => [:prim_func_get,     99_999],
      '!!+s'   => [:prim_func_get_str, 99_999],
      '!+='    => [:prim_func_set_add, 99_999],
      'chr'    => [:prim_func_chr,     99_999],
      'error'  => [:prim_func_error,   99_999]
   }.freeze

   def self.deep_copy(arr)
      Marshal.load(Marshal.dump(arr))
   end
end
