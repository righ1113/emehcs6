# frozen_string_literal: true
# rbs_inline: enabled

require './lib/emehcs_const'
require './lib/emehcs_prim'

# EmehcsBase クラス
class EmehcsBase
   include EmehcsConst
   include EmehcsPrim

   attr_accessor :stack    #: Array[expr?]
   attr_reader   :env      #: Hash[String, Array[expr]]
   attr_reader   :env_init #: expr

   # @rbs () -> void
   def initialize
      @stack    = []
      @env      = Hash.new { |h, k| h[k] = [] }
      @env_init = B.new('in')
   end

   # @rbs (Array[expr?]) { (expr) -> void } -> void
   def run(_, &) = 7

   private

   # @rbs (untyped, untyped) -> untyped
   def as_x(type, expr)
      raise "No as #{type}, #{expr}" unless expr.is_a?(type)
      expr.val
   end

   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_p(n, &)
      iiy = @stack.pop
      iix = @stack.pop
      # return yield B.new(iiy == iix) if n == 3

      run [iiy] do |iy|
         run [iix] do |ix|
            case n
            in 0 then yield I.new((as_x I, ix) + (as_x I, iy))
            in 1 then yield I.new((as_x I, ix) - (as_x I, iy))
            in 2 then yield B.new((as_x I, ix) < (as_x I, iy))
            in 3 then yield B.new(ix == iy)
            in 4 then yield B.new((as_x B, ix) || (as_x B, iy))
            in 5 then yield B.new((as_x B, ix) && (as_x B, iy))
            in 6 then yield B.new(ix != iy)
            in 7 then yield I.new((as_x I, iy) % (as_x I, ix))
            else raise "no n. #{n}"
            end
         end
      end
   end

   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_if(_, &bk)
      run [@stack.pop] do |ib|
         if as_x B, ib
            run [@stack.pop] do |th|
               @stack.pop
               yield th
            end
         else
            @stack.pop
            run([@stack.pop]) { |a| bk.call(a) }
         end
      end
   end

   # @rbs () -> untyped
   def my_pop
      ret = @stack.pop
      raise '.pop->nil!' if ret.nil?
      ret
   end

   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_cond(_, &)
      run [@stack.pop] do |ib|
         if as_x B, ib
            run [@stack.pop] do |th|
               while my_pop != @env_init do end
               yield th
            end
         else
            @stack.pop
            prim_func_cond 0, &
         end
      end
   end

   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_cons(_, &)
      run [@stack.pop] do |list|
         run [@stack.pop] do |item|
            list_val = as_x LD, list
            ret1 = EmehcsConst.deep_copy list_val
            ret2 = ret1.unshift(item)
            # ret2 = [item] + list_val
            ret3 = LD.new(ret2)
            yield ret3
         end
      end
   end

   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_len(_, &)
      run [@stack.pop] do |list|
         yield I.new(as_x(LD, list).size)
      end
   end

   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_len_str(_, &)
      run [@stack.pop] do |str|
         ret = I.new(as_x(S, str).length)
         yield ret
      end
   end

   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_car(_, &)
      run [stack.pop] do |list_expr|
         list_val = as_x(LD, list_expr)
         ret      = list_val[0]
         yield ret
      end
   end

   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_cdr(_, &)
      run [stack.pop] do |list_expr|
         list_val = as_x(LD, list_expr)
         ret      = list_val[1..]
         yield LD.new(ret)
      end
   end
end
