# frozen_string_literal: true
# rbs_inline: enabled

require './lib/emehcs_const'

# EmehcsParse クラス
class EmehcsParse
   include EmehcsConst

   # @rbs (String) -> Array[expr]
   def self.parse(str)
      str2 =   str
               .gsub('->', '')               # -> を消す
               .gsub('let', '')              # let in を消す
               .gsub('case', 'cond')         # case を cond に
               .gsub(/--.*/, '')             # .ein のコメントを消す
               .gsub(/;.*/, '').gsub('<-', '').gsub(/<(?=[a-zA-Z])|(?<=[a-zA-Z0-9])>/, '')
               .gsub('[', '(').gsub(']', ' ]')
               .gsub('(', '( ').gsub(')', ' )')
               .gsub(/\A/, ' ').gsub(/\z/, ' ')
               .gsub('""', ':s')
      str3 = str2
      str2.scan(/(".+?")/).each do |expr|
         str3 = str3.gsub(expr[0], "#{expr[0].gsub('"', '').gsub(' ', '%')}:s")
      end
      parse_sub str3.split, [] # str3.split で文字列から配列へ
   end

   # @rbs (Array[String], Array[expr]) -> Array[expr]
   def self.parse_sub(data, acc)
      case data
      in [] then acc
      in [x, *xs]
         case x
         in '('
            xs2, acc2 = parse_sub(xs, [])
            parse_sub(xs2, acc + [acc2])
         in ')' then [xs, L.new(acc)]
         in ']' then [xs, LD.new(acc)]
         in 'True' then parse_sub xs, acc + [B.new(true)]
         in 'False' then parse_sub xs, acc + [B.new(false)]
         else
            if PRIM_FUNC_TBL.key?(x) then parse_sub xs, acc + [Op1.new(x)]
            elsif x[-2..] == ':s' then parse_sub xs, acc + [S.new(x[0..-3].gsub('%', ' '))]
            elsif x[0] == '=' && x[1] != '=' then parse_sub xs, acc + [SepV.new(x[1..], 0)]
            elsif x[0] == '`' then parse_sub xs, acc + [SepV.new(x[1..], 1)]
            elsif x[0] == '>' then parse_sub xs, acc + [SepF.new(x[1..])]
            elsif /\A[-+]?\d+\z/ =~ x then parse_sub xs, acc + [I.new(x.to_i)] # 数値
            else parse_sub xs, acc + [Op2.new(x)]
            end
         end
      end
   end
end
