# frozen_string_literal: true
# rbs_inline: enabled

require 'readline'
require './lib/emehcs_const'
require './lib/emehcs_parse'
require_relative '../coron_to_eme'

# EmehcsRepl クラス
class EmehcsRepl
   # @rbs (Emehcs) -> void
   def initialize(obj)
      @emehcs_obj = obj
      return unless File.exist? EmehcsConst::READLINE_HIST_FILE
      File.open(EmehcsConst::READLINE_HIST_FILE) do |f|
         f.readlines.each do |d|
            Readline::HISTORY.push d.chomp
         end
      end
   end

   # @rbs () -> EmehcsRepl
   def prelude
      (puts 'no prelude.'; return) unless File.exist? EmehcsConst::PRELUDE_FILE
      codes = []
      File.open(EmehcsConst::PRELUDE_FILE, 'r') do |f|
         codes = f.read.split('|')
      end
      codes.each do |c|
         @emehcs_obj.run(EmehcsParse.parse(c)) { it }
      end
      self
   end

   # @rbs () -> void
   def repl
      puts EmehcsConst::EMEHCS_VERSION
      loop do
         begin
            input = Readline.readline('emehcs> ', true)
            # input = 'loadFile ./sample/bf.eme'
            if input == 'exit' || input.nil?
               puts "\nBye!"
               File.open(EmehcsConst::READLINE_HIST_FILE, 'w') do |f2|
                  Readline::HISTORY.each { f2.puts it }
               end
               break
            end
            prompt = input.chomp
            if prompt[0..7] == 'loadFile'
               path = prompt.sub(/\AloadFile\s*/, '').strip
               source = File.read(path, encoding: Encoding::UTF_8)
               source = CoronToEme.transpile(source) if File.extname(path) == '.coron'
               codes = source.split('|')
               codes.each do |c|
                  @emehcs_obj.run(EmehcsParse.parse(c)) do |x|
                     puts x.to_s
                           .gsub('#<struct EmehcsConst::S val=', '')
                           .gsub('#<struct EmehcsConst::B val=', '')
                           .gsub('#<struct EmehcsConst::LD val=', '')
                           .gsub('#<struct EmehcsConst::I val=', '')
                           .gsub('>', '')
                  end
               end
            elsif prompt.include?('|')
               # normal かつ '|' 使用
               prompt.split('|').each do |c|
                  @emehcs_obj.run(EmehcsParse.parse(c)) { puts it }
               end
            else
               # normal
               @emehcs_obj.run(EmehcsParse.parse(prompt)) do |x|
                  puts x.to_s
                        .gsub('#<struct EmehcsConst::S val=', '')
                        .gsub('#<struct EmehcsConst::B val=', '')
                        .gsub('#<struct EmehcsConst::LD val=', '')
                        .gsub('#<struct EmehcsConst::I val=', '')
                        .gsub('>', '')
               end
            end
         rescue RuntimeError => e
            puts "#{e.class}, #{e.message}"
         end
      end
   end
end
