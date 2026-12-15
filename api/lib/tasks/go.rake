namespace :go do
  desc "ポケモンGO に存在する図鑑番号の同梱ファイル (config/go_dex.json) を更新する"
  task update_dex: :environment do
    numbers = GoDex.fetch_numbers
    File.write(GoDex::FILE, JSON.pretty_generate(source: GoDex::SOURCE, updated_at: Time.now.utc.iso8601, dex_numbers: numbers) + "\n")
    puts "#{numbers.size} 種を #{GoDex::FILE} に書き込みました"
  end
end
