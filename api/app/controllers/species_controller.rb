# 図鑑の選択肢。PokéAPI の一覧(全国図鑑 1〜1025, 日本語名つき)を1日キャッシュして返す
class SpeciesController < ApplicationController
  def index
    list = Rails.cache.fetch("species_list", expires_in: 1.day) do
      PokeApi.species_list
    end
    # go: ポケモンGO に実装済みか (キャッシュ対象外。go_dex.json の更新を即反映するため)
    go = GoDex.numbers
    render json: list.map { |sp| sp.merge(go: go.include?(sp[:id])) }
  rescue PokeApi::Error
    render json: { error: "PokéAPI に接続できません" }, status: :bad_gateway
  end
end
