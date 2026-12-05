# frozen_string_literal: true
# rbs_inline: enabled

require './lib/emehcs_base'

# Emehcs クラス
class Emehcs < EmehcsBase
   # @rbs () -> void
   def initialize
      super
      @env.bindings['in'] << @env_init
   end

   # @rbs (Array[expr]) { (expr) -> void } -> void
   def run(code, &)
      case code
      in []
         # p "Depth: #{caller_locations.size}"
         yield @stack.pop
      in [x, *xs]
         # p x if x.instance_of?(String)
         env_last = lookup_env(x.val)&.last
         case x
         in I | B | S | LD | L | Closure | Op1 then run_sub x, xs, x.val, &
         in                                Op2 then run_sub env_last, xs, x.val, &
         in SepF then                               run_sub_sep       xs, x.val, 2,      @stack.pop, &
         in SepV then run([@stack.pop]) {           run_sub_sep       xs, x.val, x.mode, it,         & }
         end
      end
   end

   private

   # @rbs (expr?, Array[expr], untyped) { (expr) -> void } -> void
   def run_sub(x, xs, d, &)
      return run([@env_init] + xs.reverse + [Op1.new('cond')], &) if d == 'cond^'
      raise "未定義変数 #{d}, #{lookup_env(d).inspect}" if x.nil?
      case [x, xs]
      in [Op1,     []] then send(*PRIM_FUNC_TBL[x.val], &)
      in [L,       []] then run x.val, &
      in [Closure, []] then run_closure x, &
      in _             then @stack.push x; run xs, &
      end
   end

   # @rbs (Array[expr], untyped, Integer, untyped) { (expr) -> void } -> void
   def run_sub_sep(xs, x_val, mode, v, &continuation)
      if mode == 2 && v.is_a?(L)
         @env.bindings[x_val] << Closure.new(v.val, @env)
         run(xs, &continuation)
      elsif mode.zero?
         @env.bindings[x_val] << v
         # ダイナミックスコープ
         run(xs, &continuation)
      else
         # レキシカルスコープ
         bindings = @env.bindings[x_val]
         bindings << v
         run(xs) do |value|
            bindings.pop
            continuation.call(value)
         end
      end
   end

   # @rbs (String) -> Array[expr]?
   def lookup_env(name)
      env = @env
      while env
         bindings = env.bindings
         return bindings[name] if bindings.key?(name) && !bindings[name].empty?

         env = env.parent
      end
      nil
   end

   # @rbs (EmehcsConst::Closure) { (expr) -> void } -> void
   def run_closure(closure, &)
      parameters = [] #: Array[EmehcsConst::SepV | EmehcsConst::SepF]
      closure.val.each do |expr|
         break unless expr.is_a?(SepV) || expr.is_a?(SepF)

         parameters << expr
      end

      evaluate_closure_arguments(closure, parameters, [], &)
   end

   # @rbs (EmehcsConst::Closure, Array[EmehcsConst::SepV | EmehcsConst::SepF], Array[expr]) { (expr) -> void } -> void
   def evaluate_closure_arguments(closure, parameters, arguments, &)
      return run_closure_body(closure, parameters, arguments, &) if arguments.length == parameters.length

      parameter = parameters[arguments.length]
      argument = @stack.pop
      raise "引数が不足しています: #{parameter.val}" if argument.nil?

      if parameter.is_a?(SepF)
         evaluate_closure_arguments(closure, parameters, arguments + [argument], &)
      else
         run([argument]) do |value|
            evaluate_closure_arguments(closure, parameters, arguments + [value], &)
         end
      end
   end

   # @rbs (EmehcsConst::Closure, Array[EmehcsConst::SepV | EmehcsConst::SepF], Array[expr]) { (expr) -> void } -> void
   def run_closure_body(closure, parameters, arguments, &)
      outer_env = @env
      @env = Environment.new(closure.env)
      parameters.zip(arguments).each do |parameter, value|
         raise "引数が不足しています: #{parameter.val}" if value.nil?

         @env.bindings[parameter.val] << value
      end
      run closure.val.drop(parameters.length) do |value|
         @env = outer_env
         yield value
      end
   ensure
      @env = outer_env if outer_env
   end
end
