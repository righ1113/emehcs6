# frozen_string_literal: true
# rbs_inline: enabled

require './lib/emehcs_const'

# EmehcsPrim モジュール
module EmehcsPrim
   include EmehcsConst

   private

   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_2up(_, &)
      run [stack.pop] do |list|
         list_val = as_x LD, list
         raise "least 2 elements: #{list_val.inspect}" if list_val.size < 2
         a, b, c = list_val[0], list_val[1], LD.new(list_val[2..])
         stack.push c
         stack.push b
         stack.push a
         yield a
      end
   end

   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_sample(_, &)
      run [stack.pop] do |list|
         yield as_x(LD, list).sample
      end
   end

   # !! (get element at index: list !! index)
   # スタック上では [list, index] の順で積まれていると仮定
   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_get(_, &)
      run [stack.pop] do |index_expr|
         index = as_x(I, index_expr)
         run [stack.pop] do |list_expr|
            list_val = as_x(LD, list_expr)
            if index.negative? || index >= list_val.size
               raise "Index out of bounds: #{index} for length #{list_val.size}"
            end
            ret = list_val[index]
            yield ret
         end
      end
   end

   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_get_str(_, &)
      run [stack.pop] do |index_expr|
         index = as_x(I, index_expr)
         run [stack.pop] do |str_expr|
            str_val = as_x(S, str_expr)
            if index.negative? || index >= str_val.length
               raise "Index out of bounds: #{index} for length #{str_val.length}"
            end
            yield S.new(str_val[index])
         end
      end
   end

   # !+= (add value to element at index: list !+= index value)
   # 例: (mem mar 1 !+=) -> mem, mar, 1 がスタックに積まれ、!+= で pop
   # !!と同様に、引数の評価順序を確認する必要があるが、ここでは仮に [list, index, value] とする
   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_set_add(_, &)
      run [stack.pop] do |value_expr|
         v = as_x(I, value_expr)
         run [stack.pop] do |index_expr|
            index = as_x(I, index_expr)
            run [stack.pop] do |list_expr|
               # p 'ihihi'
               list_val = as_x(LD, list_expr)
               # p "ihihi2 #{list_val}"
               if index.negative? || index >= list_val.size
                  raise "Index out of bounds: #{index} for length #{list_val.size}"
               end

               # 不変性のため新しいリストを作成（必要に応じて元のリストを返すか、計算結果の要素を返すか）
               # BF の文脈ではポインタ先の値を変更することになるが、この関数は値を返す実装とする
               get = as_x I, list_val[index]
               # p "ihihi3 #{index}, #{get}, #{v}"
               list_val[index] = I.new(get + v)
               yield LD.new(list_val)
            end
         end
      end
   end

   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_chr(_, &)
      run [stack.pop] do |int|
         yield S.new(as_x(I, int).chr)
      end
   end

   # @rbs (Integer) { (expr) -> void } -> void
   def prim_func_error(_, &)
      raise as_x S, stack.pop
   end
end
