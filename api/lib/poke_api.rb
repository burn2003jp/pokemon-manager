require "net/http"
require "json"

# PokéAPI (https://pokeapi.co/) の薄いクライアント。
# 取得結果は Species テーブルにキャッシュし、2回目以降は外部通信しない。
module PokeApi
  BASE = "https://pokeapi.co/api/v2".freeze

  class Error < StandardError; end

  module_function

  # 図鑑番号から Species を返す（無ければ PokéAPI から取得して保存）
  def find_or_fetch_species(id)
    Species.find_by(id: id) || create_species(id)
  end

  def create_species(id)
    pokemon = get_json("#{BASE}/pokemon/#{Integer(id)}")
    species = get_json("#{BASE}/pokemon-species/#{Integer(id)}")
    ja = species["names"].find { |n| n["language"]["name"] == "ja-Hrkt" || n["language"]["name"] == "ja" }
    Species.create!(
      id: pokemon["id"],
      name: pokemon["name"],
      name_ja: ja && ja["name"],
      types: pokemon["types"].map { |t| t["type"]["name"] },
      image_url: pokemon.dig("sprites", "other", "official-artwork", "front_default") || pokemon.dig("sprites", "front_default")
    )
  end

  def get_json(url)
    res = Net::HTTP.get_response(URI(url))
    raise Error, "PokéAPI error: #{res.code}" unless res.is_a?(Net::HTTPSuccess)
    JSON.parse(res.body)
  rescue SocketError, Net::OpenTimeout, Net::ReadTimeout => e
    raise Error, e.message
  end
end
