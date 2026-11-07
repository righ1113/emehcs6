# frozen_string_literal: true
# rbs_inline: enabled

require './lib/emehcs_base'

# Emehcs クラス
class Emehcs < EmehcsBase
   # @rbs () -> void
   def initialize
      super
      @env['in'] << @env_init
   end

   # @rbs (Array[expr]) { (expr) -> void } -> void
   def run(code, &)
      case code
      in []
         # p "Depth: #{caller_locations.size}"
         yield @stack.pop
      in [x, *xs]
         # p x if x.instance_of?(String)
         env_last = @env[x.val]&.last
         case x
         in I | B | S | LD | L | Op1 then run_sub x,        xs, x.val, &
         in                      Op2 then run_sub env_last, xs, x.val, &
         in SepF then                     run_sub_sep       xs, x.val, 0,      @stack.pop, &
         in SepV then run([@stack.pop]) { run_sub_sep       xs, x.val, x.mode, it,         & }
         end
      end
   rescue SystemStackError
      # p "stack: #{@stack}"
      ret =  @env['ouv']&.last.to_s
                        .gsub('#<struct EmehcsConst::S val=', '')
                        .gsub('#<struct EmehcsConst::B val=', '')
                        .gsub('#<struct EmehcsConst::LD val=', '')
                        .gsub('#<struct EmehcsConst::I val=', '')
                        .gsub('>', '')
      puts "env: #{ret}"
   end

   private

   # @rbs (expr?, Array[expr], untyped) { (expr) -> void } -> void
   def run_sub(x, xs, d, &)
      return run([@env_init] + xs.reverse + [Op1.new('cond')], &) if d == 'cond^'
      raise "未定義変数 #{d}, #{@env[d]}" if x.nil?
      case [x, xs]
      in [Op1, []] then send(*PRIM_FUNC_TBL[x.val], &)
      in [L,   []] then                run  x.val,  &
      in _         then @stack.push x; run  xs,     &
      end
   end

   # @rbs (Array[expr], untyped, Integer, untyped) { (expr) -> void } -> void
   def run_sub_sep(xs, x_val, mode, v, &)
      @env[x_val] << v
      if mode.zero?
         # ダイナミックスコープ
         run(xs) { yield it }
      else
         # レキシカルスコープ
         run(xs) { @env[x_val].pop; yield it }
      end
   end
end
