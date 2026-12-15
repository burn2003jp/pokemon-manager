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

  GRAPHQL_URL = "https://graphql.pokeapi.co/v1beta2".freeze
  SPECIES_QUERY = <<~GQL.freeze
    { pokemonspecies(where: {id: {_lte: 1025}}, order_by: {id: asc}) {
        id name
        pokemonspeciesnames(where: {language: {name: {_in: ["ja-Hrkt", "ja"]}}}) { name }
    } }
  GQL

  # 図鑑の選択肢 [{ id:, name:, name_ja: }]。GraphQL で日本語名まで1回で取得する
  def species_list
    res = Net::HTTP.post(URI(GRAPHQL_URL), { query: SPECIES_QUERY }.to_json, "Content-Type" => "application/json")
    raise Error, "PokéAPI GraphQL error: #{res.code}" unless res.is_a?(Net::HTTPSuccess)
    JSON.parse(res.body).dig("data", "pokemonspecies").map do |sp|
      { id: sp["id"], name: sp["name"], name_ja: sp.dig("pokemonspeciesnames", 0, "name") }
    end
  rescue SocketError, Net::OpenTimeout, Net::ReadTimeout, JSON::ParserError, NoMethodError => e
    raise Error, e.message
  end

  def get_json(url)
    res = Net::HTTP.get_response(URI(url))
    raise Error, "PokéAPI error: #{res.code}" unless res.is_a?(Net::HTTPSuccess)
    JSON.parse(res.body)
  rescue SocketError, Net::OpenTimeout, Net::ReadTimeout => e
    raise Error, e.message
  end
end
