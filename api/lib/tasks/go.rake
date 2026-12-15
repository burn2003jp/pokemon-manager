require "net/http"
require "json"

namespace :go do
  desc "ポケモンGO に存在する図鑑番号の一覧 (config/go_dex.json) を更新する"
  task :update_dex do
    url = "https://pokemon-go-api.github.io/pokemon-go-api/api/pokedex.json"
    res = Net::HTTP.get_response(URI(url))
    abort "取得に失敗: #{res.code}" unless res.is_a?(Net::HTTPSuccess)
    numbers = JSON.parse(res.body).map { |e| e["dexNr"] }.uniq.sort
    path = Rails.root.join("config/go_dex.json")
    File.write(path, JSON.pretty_generate(source: url, updated_at: Time.now.utc.iso8601, dex_numbers: numbers) + "\n")
    puts "#{numbers.size} 種を #{path} に書き込みました"
  end
end
