# frozen_string_literal: true

# $ export RUBY_THREAD_VM_STACK_SIZE=10485760 をやってから
# http://www.geocities.jp/m_hiroi/light/abcruby11.html
class Memoize
   def initialize(name)
      @table = {}
      str = <<~"DEF"
         def #{name}(*args)
            unless z = @table[args]
               z = super(*args)
               @table[args] = z
            end
            z
         end
      DEF
      eval str, binding, __FILE__, __LINE__
   end
end

def ackermann(m, n)
   if m.zero?
      n + 1
   elsif n.zero?
      ackermann(m - 1, 1)
   else
      ackermann(m - 1, ackermann(m, n - 1))
   end
end

# Thread.current[:max_stack_size] = 50 * 1024 * 1024

# 実行例
# puts ackermann(4, 1)
m = Memoize.new(:ackermann)
p m.ackermann(4, 1)
