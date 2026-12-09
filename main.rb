# frozen_string_literal: true

# $ ruby main.rb

# 参考：https://www.nct9.ne.jp/m_hiroi/ruby/abcruby15.html

require './lib/emehcs'
require './lib/emehcs_repl'

# TailCall クラス
class TailCall < Emehcs
   def initialize(name)
      super()
      @first = true
      str = <<~"DEF"
         def #{name}(*args)
            if @first
               @first = false
               value = super(*args)
               while value.instance_of?(Proc)
                  value = value.call
               end
               @first = true
               value
            else
               captured_env = @env
               proc do
                  previous_env = @env
                  self.env = captured_env
                  begin
                     super(*args)
                  ensure
                     self.env = previous_env
                  end
               end
            end
         end
      DEF
      eval str, binding, __FILE__, __LINE__
   end
end

if __FILE__ == $PROGRAM_NAME
   emehcs = TailCall.new(:run)
   repl   = EmehcsRepl.new(emehcs)
   repl.prelude.repl
end
